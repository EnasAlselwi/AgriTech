<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFieldRequest;
use App\Http\Requests\Farm\UpdateFieldRequest;
use App\Models\Crop;
use App\Models\CropVariety;
use App\Models\Farm;
use App\Models\Field;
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
        $field = $farm->fields()->create($data);

        return response()->json([
            'success' => true,
            'data' => $field->load(self::FIELD_RELATIONS),
        ], 201);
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
