<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\StoreSensorRequest;
use App\Http\Requests\IoT\UpdateSensorRequest;
use App\Models\Esp32Device;
use App\Models\Field;
use App\Models\Sensor;
use App\Models\SensorType;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Str;

class SensorController extends Controller
{
    private const SENSOR_RELATIONS = ['field.farm', 'device', 'latestReading'];

    public function sensorTypes(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => SensorType::query()
                ->where('is_active', true)
                ->orderBy('sort_order')
                ->orderBy('sensor_type_id')
                ->get(),
        ]);
    }

    public function indexAll(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! $user?->isFarmer() && ! $user?->isAdmin()) {
            abort(403, 'Farmer or administrator role required.');
        }

        $query = Sensor::query()
            ->with(self::SENSOR_RELATIONS)
            ->orderBy('sensor_id');

        if ($user->isFarmer()) {
            $farmerId = $user->farmer()->firstOrFail()->farmer_id;
            $query->whereHas('field.farm', fn ($q) => $q->where('farmer_id', $farmerId));
        }

        if ($request->filled('farm_id')) {
            $farmId = (int) $request->query('farm_id');
            $query->whereHas('field', fn ($q) => $q->where('farm_id', $farmId));
        }

        if ($request->filled('field_id')) {
            $query->where('field_id', (int) $request->query('field_id'));
        }

        if ($request->filled('status')) {
            $query->where('status', (string) $request->query('status'));
        }

        return response()->json([
            'success' => true,
            'data' => $query->get(),
        ]);
    }

    public function index(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        return response()->json([
            'success' => true,
            'data' => $field->sensors()->with(self::SENSOR_RELATIONS)->orderBy('sensor_id')->get(),
        ]);
    }

    public function store(StoreSensorRequest $request, Field $field): JsonResponse
    {
        Gate::authorize('update', $field);

        $data = $request->validated();
        $device = Esp32Device::query()->findOrFail((int) $data['device_id']);
        Gate::authorize('assignSensor', $device);

        if (empty($data['serial_number'])) {
            $data['serial_number'] = $this->generateUniqueSerial((string) $data['sensor_type'], $field->field_id);
        }

        $sensor = $field->sensors()->create([
            ...$data,
            'connection_state' => 'not_connected',
        ]);

        return response()->json([
            'success' => true,
            'data' => $sensor->load(self::SENSOR_RELATIONS),
        ], 201);
    }

    private function generateUniqueSerial(string $sensorType, int $fieldId): string
    {
        $prefix = strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $sensorType));
        if ($prefix === '') {
            $prefix = 'SNS';
        }
        do {
            $candidate = sprintf('%s-F%d-%s', $prefix, $fieldId, strtoupper(Str::random(5)));
        } while (Sensor::query()->where('serial_number', $candidate)->exists());

        return $candidate;
    }

    public function show(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        return response()->json([
            'success' => true,
            'data' => $sensor->load(self::SENSOR_RELATIONS),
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

        if (isset($data['device_id'])) {
            $targetDevice = Esp32Device::query()->findOrFail((int) $data['device_id']);
            Gate::authorize('assignSensor', $targetDevice);
        }

        $sensor->fill($data);
        $sensor->save();

        return response()->json([
            'success' => true,
            'data' => $sensor->refresh()->load(self::SENSOR_RELATIONS),
        ]);
    }

    public function destroy(Sensor $sensor): JsonResponse
    {
        Gate::authorize('delete', $sensor);

        if ($sensor->readings()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete sensor with recorded readings.',
            ], 409);
        }

        $sensor->delete();

        return response()->json([
            'success' => true,
            'message' => 'Sensor deleted.',
        ]);
    }
}
