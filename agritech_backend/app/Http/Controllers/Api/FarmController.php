<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFarmRequest;
use App\Http\Requests\Farm\UpdateFarmRequest;
use App\Models\District;
use App\Models\Farm;
use App\Models\Governorate;
use App\Services\FarmImageService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class FarmController extends Controller
{
    private const FARM_RELATIONS = [
        'governorateRef',
        'districtRef',
        'fields.crop',
        'fields.variety',
        'fields.sensors.device',
        'fields.sensors.latestReading',
    ];

    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Farm::class);

        $user = $request->user();
        $query = Farm::query()->with(self::FARM_RELATIONS);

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
        $data = collect($request->validated())->except(['image', 'farmer_id'])->all();
        $data = $this->syncGeographicLabels($data);

        if ($request->hasFile('image')) {
            $data['image_url'] = $imageService->storeCompressed($request->file('image'));
        }

        $farm = Farm::query()->create([
            ...$data,
            'farmer_id' => $farmer->farmer_id,
        ]);

        return response()->json([
            'success' => true,
            'data' => $farm->load(self::FARM_RELATIONS),
        ], 201);
    }

    public function show(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->load(self::FARM_RELATIONS),
        ]);
    }

    public function update(UpdateFarmRequest $request, Farm $farm, FarmImageService $imageService): JsonResponse
    {
        Gate::authorize('update', $farm);

        $data = collect($request->validated())->except(['image', 'remove_image', 'farmer_id'])->all();
        $data = $this->syncGeographicLabels($data);

        if ($request->hasFile('image')) {
            $imageService->deleteByUrl($farm->image_url);
            $data['image_url'] = $imageService->storeCompressed($request->file('image'));
        } elseif ($request->boolean('remove_image')) {
            $imageService->deleteByUrl($farm->image_url);
            $data['image_url'] = null;
        }

        $farm->fill($data);
        $farm->save();

        return response()->json([
            'success' => true,
            'data' => $farm->refresh()->load(self::FARM_RELATIONS),
        ]);
    }

    public function destroy(Farm $farm, FarmImageService $imageService): JsonResponse
    {
        Gate::authorize('delete', $farm);

        $oldImageUrl = $farm->image_url;
        $farm->delete();
        $imageService->deleteByUrl($oldImageUrl);

        return response()->json([
            'success' => true,
            'message' => 'Farm deleted.',
        ]);
    }

    /**
     * Keeps canonical text columns synchronized when reference IDs are supplied
     * while preserving backwards compatibility for legacy text-only callers.
     *
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    private function syncGeographicLabels(array $data): array
    {
        if (! empty($data['governorate_id'])) {
            $gov = Governorate::query()->find((int) $data['governorate_id']);
            if ($gov !== null) {
                $data['governorate'] = $gov->name_ar;
            }
        }

        if (! empty($data['district_id'])) {
            $dist = District::query()->find((int) $data['district_id']);
            if ($dist !== null) {
                $data['district'] = $dist->name_ar;
            }
        }

        return $data;
    }
}
