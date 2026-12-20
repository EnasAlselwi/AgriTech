<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFarmRequest;
use App\Http\Requests\Farm\UpdateFarmRequest;
use App\Models\Farm;
use App\Services\FarmImageService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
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

    public function store(StoreFarmRequest $request, FarmImageService $imageService): JsonResponse
    {
        Gate::authorize('create', Farm::class);

        $farmer = $request->user()->farmer()->firstOrFail();
        $data = collect($request->validated())->except(['image'])->all();

        if ($request->hasFile('image')) {
            $data['image_url'] = $imageService->storeCompressed($request->file('image'));
        }

        $farm = Farm::query()->create([
            ...$data,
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

    public function update(UpdateFarmRequest $request, Farm $farm, FarmImageService $imageService): JsonResponse
    {
        Gate::authorize('update', $farm);

        $data = collect($request->validated())->except(['image', 'remove_image'])->all();
        $oldImageUrl = $farm->image_url;
        $newImageUrl = null;
        $shouldDeleteOldImage = false;

        if ($request->hasFile('image')) {
            $newImageUrl = $imageService->storeCompressed($request->file('image'));
            $data['image_url'] = $newImageUrl;
            $shouldDeleteOldImage = true;
        } elseif ($request->boolean('remove_image')) {
            $data['image_url'] = null;
            $shouldDeleteOldImage = true;
        }

        $farm->fill($data);
        $farm->save();

        if ($shouldDeleteOldImage) {
            $imageService->deleteByUrl($oldImageUrl);
        }

        return response()->json([
            'success' => true,
            'data' => $farm->refresh(),
        ]);
    }

    public function destroy(Farm $farm, FarmImageService $imageService): JsonResponse
    {
        Gate::authorize('delete', $farm);

        if (
            $farm->products()->exists() ||
            $farm->diseaseCaseLogs()->exists() ||
            $farm->fields()->whereHas('sensors')->exists()
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete farm with linked sensors, products, or diagnoses.',
            ], 409);
        }

        $oldImageUrl = $farm->image_url;

        DB::transaction(function () use ($farm): void {
            $farm->fields()->delete();
            $farm->delete();
        });

        $imageService->deleteByUrl($oldImageUrl);

        return response()->json([
            'success' => true,
            'message' => 'Farm deleted.',
        ]);
    }
}
