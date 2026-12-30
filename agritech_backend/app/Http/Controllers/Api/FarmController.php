<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFarmRequest;
use App\Http\Requests\Farm\UpdateFarmRequest;
use App\Models\Farm;
use App\Services\FarmImageService;
use Illuminate\Database\QueryException;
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
        $query = Farm::query()->with([
            'fields.sensors.device',
            'fields.sensors.latestReading',
        ]);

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
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = Farm::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingFarmResponse($existing, (int) $farmer->farmer_id, $data);
            }
        }

        if ($request->hasFile('image')) {
            $data['image_url'] = $imageService->storeCompressed($request->file('image'));
        }

        try {
            $farm = Farm::query()->create([
                ...$data,
                'farmer_id' => $farmer->farmer_id,
            ]);
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = Farm::query()->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingFarmResponse($existing, (int) $farmer->farmer_id, $data);
                }
            }
            throw $e;
        }

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $farm,
        ], 201);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingFarmResponse(Farm $existing, int $farmerId, array $data): JsonResponse
    {
        if ((int) $existing->farmer_id !== $farmerId) {
            return $this->idempotencyConflictResponse('farm');
        }

        $matches = (string) $existing->farm_name === (string) ($data['farm_name'] ?? '')
            && (string) ($existing->governorate ?? '') === (string) ($data['governorate'] ?? '')
            && (string) ($existing->district ?? '') === (string) ($data['district'] ?? '')
            && (string) ($existing->address ?? '') === (string) ($data['address'] ?? '');

        if (! $matches) {
            return $this->idempotencyConflictResponse('farm');
        }

        return response()->json([
            'success' => true,
            'deduplicated' => true,
            'data' => $existing,
        ]);
    }

    private function idempotencyConflictResponse(string $resource): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => "Conflict: client_event_id has already been used with a different {$resource} payload.",
            'error_code' => 'IDEMPOTENCY_PAYLOAD_CONFLICT',
        ], 409);
    }

    public function show(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->load([
                'fields.sensors.device',
                'fields.sensors.latestReading',
            ]),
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
