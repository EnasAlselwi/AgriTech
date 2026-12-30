<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreDiagnosisRequest;
use App\Models\DiseaseCaseLog;
use App\Models\Farm;
use App\Services\DiagnosisImageService;
use App\Services\DiseaseLabelResolver;
use App\Services\NotificationDispatchService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class DiagnosisController extends Controller
{
    public function __construct(
        private readonly NotificationDispatchService $notifications,
    ) {}
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = DiseaseCaseLog::query()->with(['farm.farmer', 'disease.treatments', 'disease.reference']);

        if ($user->isFarmer()) {
            $farmer = $user->farmer()->firstOrFail();
            $query->whereHas('farm', fn ($q) => $q->where('farmer_id', $farmer->farmer_id));
        } elseif (! $user->isAdmin()) {
            abort(403, 'Farmer or admin role required.');
        }

        return response()->json([
            'success' => true,
            'data' => $query->orderByDesc('detected_at')->get(),
        ]);
    }

    public function store(
        StoreDiagnosisRequest $request,
        DiagnosisImageService $imageService,
        DiseaseLabelResolver $labelResolver,
    ): JsonResponse {
        $data = collect($request->validated())->except(['image'])->all();
        $farm = Farm::query()->findOrFail($data['farm_id']);
        Gate::authorize('view', $farm);

        if (! empty($data['client_event_id'])) {
            $existing = DiseaseCaseLog::query()
                ->where('farm_id', $farm->farm_id)
                ->where('client_event_id', $data['client_event_id'])
                ->first();

            if ($existing) {
                return response()->json([
                    'success' => true,
                    'deduplicated' => true,
                    'data' => $existing->load(['farm.farmer', 'disease.treatments', 'disease.reference']),
                ]);
            }
        }

        if ($request->hasFile('image')) {
            $data['image_url'] = $imageService->storeCompressed($request->file('image'));
        }

        $label = $data['predicted_label'] ?? null;
        if (is_string($label) && trim($label) !== '') {
            $canonical = $labelResolver->canonicalLabel($label);
            if ($canonical !== null) {
                $data['predicted_label'] = $canonical;
                $data['disease_id'] = $labelResolver->resolveDiseaseId($canonical);
            } elseif (in_array($label, DiseaseLabelResolver::VALID_LABELS, true)) {
                $data['disease_id'] = $labelResolver->resolveDiseaseId($label);
            }
        }

        if (isset($data['probabilities_json']) && is_string($data['probabilities_json'])) {
            $decoded = json_decode($data['probabilities_json'], true);
            $data['probabilities_json'] = is_array($decoded) ? $decoded : null;
        }

        $caseLog = DiseaseCaseLog::query()->create([
            ...$data,
            'detected_at' => $data['detected_at'] ?? now()->toDateTimeString(),
        ]);

        // Safely persist & queue diagnosis completion notification without failing the response.
        $this->notifications->notifyDiagnosisCompleted($caseLog, $farm);

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $caseLog->load(['farm.farmer', 'disease.treatments', 'disease.reference']),
        ], 201);
    }

    public function show(DiseaseCaseLog $caseLog): JsonResponse
    {
        Gate::authorize('view', $caseLog);

        return response()->json([
            'success' => true,
            'data' => $caseLog->load(['farm.farmer', 'disease.treatments', 'disease.reference']),
        ]);
    }

    public function verify(Request $request, DiseaseCaseLog $caseLog): JsonResponse
    {
        Gate::authorize('admin');

        $validated = $request->validate([
            'verification_status' => ['required', 'string', Rule::in(['pending', 'verified', 'rejected'])],
            'verification_note' => ['nullable', 'string', 'max:1000'],
        ]);

        $caseLog->verification_status = $validated['verification_status'];
        $caseLog->verification_note = $validated['verification_note'] ?? $caseLog->verification_note;
        $caseLog->verified_by = $request->user()->user_id;
        $caseLog->verified_at = now();
        $caseLog->save();

        return response()->json([
            'success' => true,
            'data' => $caseLog->refresh()->load(['farm', 'disease.treatments']),
        ]);
    }

    public function destroy(DiseaseCaseLog $caseLog, DiagnosisImageService $imageService): JsonResponse
    {
        Gate::authorize('delete', $caseLog);

        $oldImageUrl = $caseLog->image_url;
        $caseLog->delete();
        $imageService->deleteByUrl($oldImageUrl);

        return response()->json([
            'success' => true,
            'message' => 'Diagnosis case log deleted.',
        ]);
    }
}
