<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\BatchSensorReadingRequest;
use App\Http\Requests\IoT\IngestSensorReadingRequest;
use App\Models\Farm;
use App\Models\Field;
use App\Models\Sensor;
use App\Services\Esp32AuthService;
use App\Services\SensorReadingService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class SensorReadingController extends Controller
{
    public function __construct(
        private readonly Esp32AuthService $esp32Auth,
        private readonly SensorReadingService $readingService,
    ) {}

    public function ingest(IngestSensorReadingRequest $request): JsonResponse
    {
        $plainKey = (string) $request->header('X-Device-Key', '');

        if ($plainKey === '') {
            throw new AuthorizationException('Missing X-Device-Key header.');
        }

        $data = $request->validated();
        $auth = $this->esp32Auth->authenticateSensorReading($plainKey, $data['serial_number']);

        $result = $this->readingService->ingestForSensor($auth['sensor'], $data);

        return response()->json([
            'success' => true,
            'deduplicated' => $result['deduplicated'],
            'recommendations_created' => $result['recommendations_created'],
            'data' => $result['reading'],
        ], $result['deduplicated'] ? 200 : 201);
    }

    public function batch(BatchSensorReadingRequest $request): JsonResponse
    {
        $plainKey = (string) $request->header('X-Device-Key', '');

        if ($plainKey === '') {
            throw new AuthorizationException('Missing X-Device-Key header.');
        }

        $results = [];

        foreach ($request->validated('readings') as $entry) {
            $auth = $this->esp32Auth->authenticateSensorReading($plainKey, $entry['serial_number']);
            $res = $this->readingService->ingestForSensor($auth['sensor'], $entry);
            $results[] = [
                'reading_id' => $res['reading']->reading_id,
                'client_event_id' => $res['reading']->client_event_id,
                'deduplicated' => $res['deduplicated'],
                'recommendations_created' => $res['recommendations_created'],
            ];
        }

        return response()->json([
            'success' => true,
            'data' => $results,
        ], 201);
    }

    public function index(Request $request, Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $validated = $request->validate([
            'from' => ['sometimes', 'date'],
            'to' => ['sometimes', 'date', 'after_or_equal:from'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:200'],
        ]);

        $perPage = (int) ($validated['per_page'] ?? 50);
        $query = $sensor->readings()
            ->with('recommendations')
            ->orderByDesc('reading_timestamp')
            ->orderByDesc('reading_id');

        if (! empty($validated['from'])) {
            $query->where('reading_timestamp', '>=', $validated['from']);
        }

        if (! empty($validated['to'])) {
            $query->where('reading_timestamp', '<=', $validated['to']);
        }

        $readings = $query->paginate($perPage);

        return response()->json([
            'success' => true,
            'data' => $readings->items(),
            'meta' => [
                'current_page' => $readings->currentPage(),
                'last_page' => $readings->lastPage(),
                'per_page' => $readings->perPage(),
                'total' => $readings->total(),
            ],
        ]);
    }

    public function latestBySensor(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $sensor->load(['field.farm', 'device']);
        $latest = $sensor->readings()
            ->with('recommendations')
            ->orderByDesc('reading_timestamp')
            ->orderByDesc('reading_id')
            ->first();

        return response()->json([
            'success' => true,
            'data' => [
                'sensor_id' => $sensor->sensor_id,
                'serial_number' => $sensor->serial_number,
                'sensor_type' => $sensor->sensor_type,
                'unit_of_measure' => $sensor->unit_of_measure,
                'status' => $sensor->status,
                'effective_connection_state' => $sensor->effective_connection_state,
                'last_seen_at' => $sensor->last_seen_at?->toISOString(),
                'field_id' => $sensor->field_id,
                'field_name' => $sensor->field?->field_name,
                'farm_id' => $sensor->field?->farm_id,
                'farm_name' => $sensor->field?->farm?->farm_name,
                'device_id' => $sensor->device_id,
                'device_code' => $sensor->device?->device_code,
                'latest_reading' => $latest,
            ],
        ]);
    }

    public function latestByField(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        $sensors = $field->sensors()
            ->with([
                'device',
                'readings' => fn ($q) => $q->orderByDesc('reading_timestamp')->orderByDesc('reading_id')->limit(1),
            ])
            ->orderBy('sensor_id')
            ->get();

        $latest = $sensors->map(fn (Sensor $sensor): array => [
            'sensor_id' => $sensor->sensor_id,
            'serial_number' => $sensor->serial_number,
            'sensor_type' => $sensor->sensor_type,
            'description' => $sensor->description,
            'unit_of_measure' => $sensor->unit_of_measure,
            'status' => $sensor->status,
            'effective_connection_state' => $sensor->effective_connection_state,
            'last_seen_at' => $sensor->last_seen_at?->toISOString(),
            'field_id' => $sensor->field_id,
            'field_name' => $field->field_name,
            'device_id' => $sensor->device_id,
            'device_code' => $sensor->device?->device_code,
            'latest_reading' => $sensor->readings->first(),
        ]);

        return response()->json([
            'success' => true,
            'data' => $latest,
        ]);
    }

    public function latestByFarm(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        $sensors = Sensor::query()
            ->whereHas('field', fn ($q) => $q->where('farm_id', $farm->farm_id))
            ->with([
                'field',
                'device',
                'readings' => fn ($q) => $q->orderByDesc('reading_timestamp')->orderByDesc('reading_id')->limit(1),
            ])
            ->orderBy('sensor_id')
            ->get();

        $latest = $sensors->map(fn (Sensor $sensor): array => [
            'sensor_id' => $sensor->sensor_id,
            'serial_number' => $sensor->serial_number,
            'sensor_type' => $sensor->sensor_type,
            'description' => $sensor->description,
            'unit_of_measure' => $sensor->unit_of_measure,
            'status' => $sensor->status,
            'effective_connection_state' => $sensor->effective_connection_state,
            'last_seen_at' => $sensor->last_seen_at?->toISOString(),
            'field_id' => $sensor->field_id,
            'field_name' => $sensor->field?->field_name,
            'device_id' => $sensor->device_id,
            'device_code' => $sensor->device?->device_code,
            'latest_reading' => $sensor->readings->first(),
        ]);

        return response()->json([
            'success' => true,
            'data' => $latest,
        ]);
    }
}
