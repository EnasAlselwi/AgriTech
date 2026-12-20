<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFarmRequest;
use App\Http\Requests\Farm\UpdateFarmRequest;
use App\Models\District;
use App\Models\Farm;
use App\Models\Governorate;
use App\Services\FarmImageService;
use Illuminate\Database\QueryException;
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
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = Farm::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingFarmResponse($existing, $farmer->farmer_id, $data);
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
                    return $this->resolveExistingFarmResponse($existing, $farmer->farmer_id, $data);
                }
            }
            throw $e;
        }

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $farm->load(self::FARM_RELATIONS),
        ], 201);
    }

    /**
     * التحقق من ملكية ومطابقة حمولة المزرعة عند إعادة إرسال نفس `client_event_id`.
     *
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
            'data' => $existing->load(self::FARM_RELATIONS),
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
