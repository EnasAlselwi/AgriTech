<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFieldRequest;
use App\Http\Requests\Farm\UpdateFieldRequest;
use App\Models\Farm;
use App\Models\Field;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class FieldController extends Controller
{
    public function index(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->fields()->orderBy('field_id')->get(),
        ]);
    }

    public function store(StoreFieldRequest $request, Farm $farm): JsonResponse
    {
        Gate::authorize('update', $farm);

        $data = $request->validated();
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = Field::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingFieldResponse($existing, (int) $farm->farm_id, $data);
            }
        }

        try {
            $field = $farm->fields()->create($data);
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = Field::query()->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingFieldResponse($existing, (int) $farm->farm_id, $data);
                }
            }
            throw $e;
        }

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $field,
        ], 201);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingFieldResponse(Field $existing, int $farmId, array $data): JsonResponse
    {
        if ((int) $existing->farm_id !== $farmId) {
            return $this->idempotencyConflictResponse('field');
        }

        $existingArea = $existing->area_value !== null ? (float) $existing->area_value : null;
        $incomingArea = isset($data['area_value']) && $data['area_value'] !== null ? (float) $data['area_value'] : null;
        $areaMatches = ($existingArea === null && $incomingArea === null)
            || ($existingArea !== null && $incomingArea !== null && abs($existingArea - $incomingArea) < 0.0001);

        $matches = (string) $existing->field_name === (string) ($data['field_name'] ?? '')
            && $areaMatches
            && (string) ($existing->area_unit ?? '') === (string) ($data['area_unit'] ?? '')
            && (string) ($existing->crop_type ?? '') === (string) ($data['crop_type'] ?? '')
            && (string) ($existing->notes ?? '') === (string) ($data['notes'] ?? '');

        if (! $matches) {
            return $this->idempotencyConflictResponse('field');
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

    public function show(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        return response()->json([
            'success' => true,
            'data' => $field->load('sensors'),
        ]);
    }

    public function update(UpdateFieldRequest $request, Field $field): JsonResponse
    {
        Gate::authorize('update', $field);

        $field->fill($request->validated());
        $field->save();

        return response()->json([
            'success' => true,
            'data' => $field->refresh(),
        ]);
    }

    public function destroy(Field $field): JsonResponse
    {
        Gate::authorize('delete', $field);

        if ($field->sensors()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete field with linked sensors.',
            ], 409);
        }

        $field->delete();

        return response()->json([
            'success' => true,
            'message' => 'Field deleted.',
        ]);
    }
}
