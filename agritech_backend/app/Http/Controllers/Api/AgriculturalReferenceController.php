<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreReferenceRequest;
use App\Http\Requests\Agriculture\UpdateReferenceRequest;
use App\Models\AgriculturalReference;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class AgriculturalReferenceController extends Controller
{
    public function index(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => AgriculturalReference::query()->orderBy('reference_id')->get(),
        ]);
    }

    public function store(StoreReferenceRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $ref = AgriculturalReference::query()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $ref,
        ], 201);
    }

    public function update(UpdateReferenceRequest $request, AgriculturalReference $reference): JsonResponse
    {
        Gate::authorize('admin');

        $reference->fill($request->validated());
        $reference->save();

        return response()->json([
            'success' => true,
            'data' => $reference->refresh(),
        ]);
    }

    public function destroy(AgriculturalReference $reference): JsonResponse
    {
        Gate::authorize('admin');

        $reference->delete();

        return response()->json([
            'success' => true,
            'message' => 'Reference deleted.',
        ]);
    }
}
