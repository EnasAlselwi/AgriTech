<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFieldRequest;
use App\Http\Requests\Farm\UpdateFieldRequest;
use App\Models\Crop;
use App\Models\CropVariety;
use App\Models\Farm;
use App\Models\Field;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class FieldController extends Controller
{
    private const FIELD_RELATIONS = ['crop', 'variety'];

    public function index(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->fields()->with(self::FIELD_RELATIONS)->orderBy('field_id')->get(),
        ]);
    }

    public function store(StoreFieldRequest $request, Farm $farm): JsonResponse
    {
        Gate::authorize('update', $farm);

        $data = $this->syncCropLabel($request->validated());
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = Field::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingFieldResponse($existing, $farm, $data);
            }
        }

        try {
            $field = $farm->fields()->create($data);
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = Field::query()->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingFieldResponse($existing, $farm, $data);
                }
            }
            throw $e;
        }

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $field->load(self::FIELD_RELATIONS),
        ], 201);
    }

    /**
     * التحقق من ملكية ومطابقة حمولة الحقل عند إعادة إرسال نفس `client_event_id`.
     *
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingFieldResponse(Field $existing, Farm $farm, array $data): JsonResponse
    {
        if ((int) $existing->farm_id !== (int) $farm->farm_id) {
            return $this->idempotencyConflictResponse('field');
        }

        $sameName = (string) $existing->field_name === (string) ($data['field_name'] ?? '');
        $sameArea = ($existing->area_value === null && ! isset($data['area_value']))
            || (isset($data['area_value']) && $existing->area_value !== null && abs((float) $existing->area_value - (float) $data['area_value']) < 0.0001);
        $sameUnit = (string) ($existing->area_unit ?? '') === (string) ($data['area_unit'] ?? '');
        $sameCrop = (string) ($existing->crop_type ?? '') === (string) ($data['crop_type'] ?? '');
        $sameNotes = (string) ($existing->notes ?? '') === (string) ($data['notes'] ?? '');

        if (! ($sameName && $sameArea && $sameUnit && $sameCrop && $sameNotes)) {
            return $this->idempotencyConflictResponse('field');
        }

        return response()->json([
            'success' => true,
            'deduplicated' => true,
            'data' => $existing->load(self::FIELD_RELATIONS),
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

    public function show(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        return response()->json([
            'success' => true,
            'data' => $field->load([...self::FIELD_RELATIONS, 'sensors']),
        ]);
    }

    public function update(UpdateFieldRequest $request, Field $field): JsonResponse
    {
        Gate::authorize('update', $field);

        $data = $this->syncCropLabel($request->validated(), $field);
        $field->fill($data);
        $field->save();

        return response()->json([
            'success' => true,
            'data' => $field->refresh()->load(self::FIELD_RELATIONS),
        ]);
    }

    public function destroy(Field $field): JsonResponse
    {
        Gate::authorize('delete', $field);

        $field->delete();

        return response()->json([
            'success' => true,
            'message' => 'Field deleted.',
        ]);
    }

    /**
     * Populates canonical `crop_type` text snapshot from reference crop/variety IDs
     * when IDs are supplied, preserving historical text for unmapped legacy fields.
     *
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    private function syncCropLabel(array $data, ?Field $existing = null): array
    {
        $hasCropIdKey = array_key_exists('crop_id', $data);
        $hasVarietyIdKey = array_key_exists('variety_id', $data);

        if (! $hasCropIdKey && ! $hasVarietyIdKey) {
            return $data;
        }

        $effectiveCropId = $hasCropIdKey ? $data['crop_id'] : $existing?->crop_id;
        $effectiveVarietyId = $hasVarietyIdKey ? $data['variety_id'] : $existing?->variety_id;

        if (! empty($effectiveVarietyId)) {
            $variety = CropVariety::query()->find((int) $effectiveVarietyId);
            if ($variety !== null) {
                $data['crop_type'] = $variety->name_ar;

                return $data;
            }
        }

        if (! empty($effectiveCropId)) {
            $crop = Crop::query()->find((int) $effectiveCropId);
            if ($crop !== null) {
                $data['crop_type'] = $crop->name_ar;

                return $data;
            }
        }

        return $data;
    }
}
