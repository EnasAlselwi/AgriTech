<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\StoreSensorRequest;
use App\Http\Requests\IoT\UpdateSensorRequest;
use App\Models\Field;
use App\Models\Sensor;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class SensorController extends Controller
{
    public function index(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        return response()->json([
            'success' => true,
            'data' => $field->sensors()->with('device')->orderBy('sensor_id')->get(),
        ]);
    }

    public function store(StoreSensorRequest $request, Field $field): JsonResponse
    {
        Gate::authorize('update', $field);

        $sensor = $field->sensors()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $sensor->load('device'),
        ], 201);
    }

    public function show(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        return response()->json([
            'success' => true,
            'data' => $sensor->load(['field', 'device']),
        ]);
    }

    public function update(UpdateSensorRequest $request, Sensor $sensor): JsonResponse
    {
        Gate::authorize('update', $sensor);

        $data = $request->validated();

        if (isset($data['field_id'])) {
            $targetField = Field::query()->findOrFail($data['field_id']);
            Gate::authorize('update', $targetField);
        }

        $sensor->fill($data);
        $sensor->save();

        return response()->json([
            'success' => true,
            'data' => $sensor->refresh()->load(['field', 'device']),
        ]);
    }

    public function destroy(Sensor $sensor): JsonResponse
    {
        Gate::authorize('delete', $sensor);

        $sensor->delete();

        return response()->json([
            'success' => true,
            'message' => 'Sensor deleted.',
        ]);
    }
}
