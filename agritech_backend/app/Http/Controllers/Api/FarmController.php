<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFarmRequest;
use App\Http\Requests\Farm\UpdateFarmRequest;
use App\Models\Farm;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class FarmController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Farm::class);

        $user = $request->user();
        $query = Farm::query()->with('fields');

        if ($user->isFarmer()) {
            $farmer = $user->farmer()->firstOrFail();
            $query->where('farmer_id', $farmer->farmer_id);
        }

        return response()->json([
            'success' => true,
            'data' => $query->orderBy('farm_id')->get(),
        ]);
    }

    public function store(StoreFarmRequest $request): JsonResponse
    {
        Gate::authorize('create', Farm::class);

        $farmer = $request->user()->farmer()->firstOrFail();

        $farm = Farm::query()->create([
            ...$request->validated(),
            'farmer_id' => $farmer->farmer_id,
        ]);

        return response()->json([
            'success' => true,
            'data' => $farm,
        ], 201);
    }

    public function show(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->load('fields'),
        ]);
    }

    public function update(UpdateFarmRequest $request, Farm $farm): JsonResponse
    {
        Gate::authorize('update', $farm);

        $farm->fill($request->validated());
        $farm->save();

        return response()->json([
            'success' => true,
            'data' => $farm->refresh(),
        ]);
    }

    public function destroy(Farm $farm): JsonResponse
    {
        Gate::authorize('delete', $farm);

        $farm->delete();

        return response()->json([
            'success' => true,
            'message' => 'Farm deleted.',
        ]);
    }
}
