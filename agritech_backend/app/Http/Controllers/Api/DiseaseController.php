<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreDiseaseRequest;
use App\Models\Disease;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class DiseaseController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => Disease::query()->with(['reference', 'treatments'])->orderBy('disease_id')->get(),
        ]);
    }

    public function show(Disease $disease): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $disease->load(['reference', 'treatments.reference']),
        ]);
    }

    public function store(StoreDiseaseRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $disease = Disease::query()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $disease->load('reference'),
        ], 201);
    }

    public function update(StoreDiseaseRequest $request, Disease $disease): JsonResponse
    {
        Gate::authorize('admin');

        $disease->fill($request->validated());
        $disease->save();

        return response()->json([
            'success' => true,
            'data' => $disease->refresh()->load('reference'),
        ]);
    }

    public function destroy(Disease $disease): JsonResponse
    {
        Gate::authorize('admin');

        $disease->delete();

        return response()->json([
            'success' => true,
            'message' => 'Disease deleted.',
        ]);
    }
}
