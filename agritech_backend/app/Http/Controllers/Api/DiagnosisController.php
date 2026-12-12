<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreDiagnosisRequest;
use App\Models\DiseaseCaseLog;
use App\Models\Farm;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class DiagnosisController extends Controller
{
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
        $farm = Farm::query()->findOrFail($data['farm_id']);
        Gate::authorize('view', $farm);

        if (! empty($data['client_event_id'])) {
            $existing = DiseaseCaseLog::query()
                ->where('client_event_id', $data['client_event_id'])
                ->first();

            if ($existing) {
                return response()->json([
                    'success' => true,
                    'deduplicated' => true,
                    'data' => $existing->load(['farm', 'disease.treatments']),
                ]);
            }
        }

        $caseLog = DiseaseCaseLog::query()->create([
            ...$data,
            'detected_at' => $data['detected_at'] ?? now()->toDateTimeString(),
        ]);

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

        $caseLog->delete();

        return response()->json([
            'success' => true,
            'message' => 'Diagnosis case log deleted.',
        ]);
    }
}
