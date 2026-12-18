<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreDiagnosisRequest;
use App\Models\DiseaseCaseLog;
use App\Models\Farm;
use App\Services\LocalImageStorageService;
use App\Services\NotificationDispatchService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;

class DiagnosisController extends Controller
{
    public function __construct(
        private readonly LocalImageStorageService $imageStorage,
        private readonly NotificationDispatchService $notifications,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = DiseaseCaseLog::query()->with(['farm', 'disease.treatments']);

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

    public function store(StoreDiagnosisRequest $request): JsonResponse
    {
        $data = $request->validated();
        unset($data['image']);

        $farm = Farm::query()->findOrFail($data['farm_id']);
        Gate::authorize('view', $farm);

        if (! empty($data['client_event_id'])) {
            $existing = DiseaseCaseLog::query()
                ->where('client_event_id', $data['client_event_id'])
                ->first();

            if ($existing) {
                $sameFarm = (int) $existing->farm_id === (int) $data['farm_id'];
                $sameDisease = ($existing->disease_id === null ? null : (int) $existing->disease_id)
                    === (isset($data['disease_id']) ? (int) $data['disease_id'] : null);
                $sameLabel = ! array_key_exists('predicted_label', $data)
                    || $data['predicted_label'] === null
                    || (string) ($existing->predicted_label ?? '') === (string) $data['predicted_label'];
                $sameConfidence = abs((float) $existing->confidence_score - (float) $data['confidence_score']) < 0.0001;

                if (! ($sameFarm && $sameDisease && $sameLabel && $sameConfidence)) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Conflict: client_event_id has already been used with a different diagnosis payload.',
                        'error_code' => 'IDEMPOTENCY_PAYLOAD_CONFLICT',
                    ], 409);
                }

                return response()->json([
                    'success' => true,
                    'deduplicated' => true,
                    'data' => $existing->load(['farm', 'disease.treatments']),
                ]);
            }
        }

        if ($request->hasFile('image')) {
            $data['image_url'] = $this->imageStorage->storePrivateDiagnosisImage($request->file('image'));
        }

        $caseLog = DiseaseCaseLog::query()->create([
            ...$data,
            'detected_at' => $data['detected_at'] ?? now()->toDateTimeString(),
        ]);

        // إرسال إشعار اكتمال التشخيص وحفظه للمزارع بأمان دون تعطيل الاستجابة عند غياب التوكن أو فشل FCM
        $this->notifications->notifyDiagnosisCompleted($caseLog, $farm);

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $caseLog->load(['farm', 'disease.treatments']),
        ], 201);
    }

    public function show(DiseaseCaseLog $caseLog): JsonResponse
    {
        Gate::authorize('view', $caseLog);

        return response()->json([
            'success' => true,
            'data' => $caseLog->load(['farm', 'disease.treatments']),
        ]);
    }

    /**
     * Streams a private diagnosis image strictly to the owning farmer or an admin.
     */
    public function image(DiseaseCaseLog $caseLog): StreamedResponse
    {
        Gate::authorize('view', $caseLog);

        $relativePath = $this->imageStorage->resolvePrivateRelativePath($caseLog->image_url);
        if ($relativePath === null || ! Storage::disk('local')->exists($relativePath)) {
            abort(404, 'Diagnosis image not found.');
        }

        return Storage::disk('local')->response($relativePath);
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

    public function destroy(DiseaseCaseLog $caseLog): JsonResponse
    {
        Gate::authorize('delete', $caseLog);

        $storedImage = $caseLog->image_url;
        $caseLog->delete();
        $this->imageStorage->deletePrivateDiagnosisImage($storedImage);

        return response()->json([
            'success' => true,
            'message' => 'Diagnosis case log deleted.',
        ]);
    }
}
