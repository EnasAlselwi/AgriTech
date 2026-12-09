<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreTreatmentRequest;
use App\Models\Treatment;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class TreatmentController extends Controller
{
    public function index(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => Treatment::query()->with(['reference', 'diseases'])->orderBy('treatment_id')->get(),
        ]);
    }

    public function store(StoreTreatmentRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validated();
        $diseaseIds = $data['disease_ids'] ?? [];
        unset($data['disease_ids']);

        $treatment = DB::transaction(function () use ($data, $diseaseIds): Treatment {
            $treatment = Treatment::query()->create($data);
            if ($diseaseIds !== []) {
                $treatment->diseases()->sync($diseaseIds);
            }

            return $treatment;
        });

        return response()->json([
            'success' => true,
            'data' => $treatment->load(['reference', 'diseases']),
        ], 201);
    }

    public function update(StoreTreatmentRequest $request, Treatment $treatment): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validated();
        $hasDiseaseIds = array_key_exists('disease_ids', $data);
        $diseaseIds = $data['disease_ids'] ?? [];
        unset($data['disease_ids']);

        DB::transaction(function () use ($treatment, $data, $hasDiseaseIds, $diseaseIds): void {
            $treatment->fill($data);
            $treatment->save();

            if ($hasDiseaseIds) {
                $treatment->diseases()->sync($diseaseIds);
            }
        });

        return response()->json([
            'success' => true,
            'data' => $treatment->refresh()->load(['reference', 'diseases']),
        ]);
    }

    public function destroy(Treatment $treatment): JsonResponse
    {
        Gate::authorize('admin');

        $treatment->delete();

        return response()->json([
            'success' => true,
            'message' => 'Treatment deleted.',
        ]);
    }
}
