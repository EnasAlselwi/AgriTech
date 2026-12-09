<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\BatchSensorReadingRequest;
use App\Http\Requests\IoT\IngestSensorReadingRequest;
use App\Models\Farm;
use App\Models\Sensor;
use App\Services\Esp32AuthService;
use App\Services\SensorReadingService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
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

    public function index(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $readings = $sensor->readings()
            ->with('recommendations')
            ->orderByDesc('reading_timestamp')
            ->paginate(50);

        return response()->json([
            'success' => true,
            'data' => $readings->items(),
            'meta' => [
                'current_page' => $readings->currentPage(),
                'last_page' => $readings->lastPage(),
                'total' => $readings->total(),
            ],
        ]);
    }

    public function latestByFarm(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        $sensors = Sensor::query()
            ->whereHas('field', fn ($q) => $q->where('farm_id', $farm->farm_id))
            ->with(['field', 'readings' => fn ($q) => $q->orderByDesc('reading_timestamp')->limit(1)])
            ->get();

        $latest = $sensors->map(fn (Sensor $sensor): array => [
            'sensor_id' => $sensor->sensor_id,
            'serial_number' => $sensor->serial_number,
            'field_id' => $sensor->field_id,
            'field_name' => $sensor->field?->field_name,
            'latest_reading' => $sensor->readings->first(),
        ]);

        return response()->json([
            'success' => true,
            'data' => $latest,
        ]);
    }
}
