<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\BatchSensorReadingRequest;
use App\Http\Requests\IoT\IngestSensorReadingRequest;
use App\Models\AgriculturalRule;
use App\Models\Farm;
use App\Models\Field;
use App\Models\Sensor;
use App\Services\Esp32AuthService;
use App\Services\SensorReadingService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpFoundation\StreamedResponse;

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

    public function deviceConfig(Request $request): JsonResponse
    {
        $plainKey = (string) $request->header('X-Device-Key', '');

        if ($plainKey === '') {
            throw new AuthorizationException('Missing X-Device-Key header.');
        }

        $auth = $this->esp32Auth->authenticateDevice($plainKey);
        $device = $auth['device'];

        $sensors = $device->sensors()
            ->where('status', 'active')
            ->orderBy('sensor_id')
            ->get(['sensor_id', 'field_id', 'serial_number', 'sensor_type', 'unit_of_measure', 'status']);

        $activeRules = AgriculturalRule::query()
            ->where('is_active', true)
            ->where('validation_status', 'approved')
            ->orderBy('priority')
            ->orderBy('rule_id')
            ->get([
                'rule_id', 'rule_code', 'rule_name', 'metric_type',
                'condition_type', 'operator', 'min_threshold', 'max_threshold', 'unit',
                'aggregation_method', 'aggregation_window_minutes', 'min_sample_count',
            ]);

        return response()->json([
            'success' => true,
            'data' => [
                'device_id' => $device->device_id,
                'device_code' => $device->device_code,
                'device_name' => $device->device_name,
                'sensors' => $sensors,
                'active_rules' => $activeRules,
                'sample_interval_seconds' => 300,
                'upload_interval_seconds' => 1800,
            ],
        ]);
    }

    public function heartbeat(Request $request): JsonResponse
    {
        $plainKey = (string) $request->header('X-Device-Key', '');
        if ($plainKey === '') {
            throw new AuthorizationException('Missing X-Device-Key header.');
        }

        $auth = $this->esp32Auth->authenticateDevice($plainKey);

        return response()->json([
            'success' => true,
            'data' => [
                'device_id' => $auth['device']->device_id,
                'device_code' => $auth['device']->device_code,
                'status' => $auth['device']->status,
                'last_seen_at' => $auth['device']->last_seen_at?->toIso8601String(),
            ],
        ]);
    }

    public function batch(BatchSensorReadingRequest $request): JsonResponse
    {
        $plainKey = (string) $request->header('X-Device-Key', '');

        if ($plainKey === '') {
            throw new AuthorizationException('Missing X-Device-Key header.');
        }

        $auth = $this->esp32Auth->authenticateDevice($plainKey);
        $results = [];

        foreach ($request->validated('readings') as $entry) {
            $sensor = $this->esp32Auth->resolveDeviceSensor($auth['device'], $entry['serial_number']);
            $res = $this->readingService->ingestForSensor($sensor, $entry);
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
            'from' => ['nullable', 'date'],
            'to' => ['nullable', 'date'],
            'per_page' => ['nullable', 'integer', 'between:1,200'],
        ]);

        $query = $sensor->readings()
            ->with('recommendations')
            ->orderByDesc('reading_timestamp');

        if (! empty($validated['from'])) {
            $query->where('reading_timestamp', '>=', $validated['from']);
        }
        if (! empty($validated['to'])) {
            $query->where('reading_timestamp', '<=', $validated['to']);
        }

        $readings = $query->paginate((int) ($validated['per_page'] ?? 50));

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

    public function summary(Request $request, Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $range = (string) $request->query('range', '24h');
        if (! in_array($range, ['24h', '7d', '30d'], true)) {
            $range = '24h';
        }

        $now = Carbon::now();
        $since = match ($range) {
            '7d' => $now->copy()->subDays(7),
            '30d' => $now->copy()->subDays(30),
            default => $now->copy()->subHours(24),
        };

        $readings = $sensor->readings()
            ->where('reading_timestamp', '>=', $since->toDateTimeString())
            ->orderBy('reading_timestamp')
            ->get();

        // Fallback: if no readings in window, return latest 24 readings so charts still render historical context
        if ($readings->isEmpty()) {
            $readings = $sensor->readings()
                ->orderByDesc('reading_timestamp')
                ->limit(24)
                ->get()
                ->reverse()
                ->values();
        }

        $bucketFormat = $range === '24h' ? 'Y-m-d H:00' : 'Y-m-d';
        $labelFormat = $range === '24h' ? 'H:i' : 'm/d';

        $grouped = $readings->groupBy(
            fn ($r) => Carbon::parse($r->reading_timestamp)->format($bucketFormat)
        );

        $points = $grouped->map(function ($group) use ($labelFormat): array {
            $firstTs = Carbon::parse($group->first()->reading_timestamp);

            return [
                'label' => $firstTs->format($labelFormat),
                'timestamp' => $firstTs->toIso8601String(),
                'temperature' => $group->avg('temperature') !== null ? round((float) $group->avg('temperature'), 2) : null,
                'air_humidity' => $group->avg('air_humidity') !== null ? round((float) $group->avg('air_humidity'), 2) : null,
                'soil_humidity' => $group->avg('soil_humidity') !== null ? round((float) $group->avg('soil_humidity'), 2) : null,
                'soil_moisture_raw_adc' => $group->avg('soil_moisture_raw_adc') !== null ? (int) round((float) $group->avg('soil_moisture_raw_adc')) : null,
                'count' => $group->count(),
            ];
        })->values();

        return response()->json([
            'success' => true,
            'data' => [
                'range' => $range,
                'points' => $points,
                'stats' => [
                    'count' => $readings->count(),
                    'temperature_avg' => $readings->avg('temperature') !== null ? round((float) $readings->avg('temperature'), 2) : null,
                    'air_humidity_avg' => $readings->avg('air_humidity') !== null ? round((float) $readings->avg('air_humidity'), 2) : null,
                    'soil_humidity_avg' => $readings->avg('soil_humidity') !== null ? round((float) $readings->avg('soil_humidity'), 2) : null,
                    'soil_moisture_raw_adc_avg' => $readings->avg('soil_moisture_raw_adc') !== null ? (int) round((float) $readings->avg('soil_moisture_raw_adc')) : null,
                ],
            ],
        ]);
    }

    /**
     * Export all sensor readings owned by the authenticated farmer (or all for admin) as UTF-8 CSV.
     * Supports optional query filters: sensor_id, farm_id, from, to.
     */
    public function exportCsv(Request $request): StreamedResponse
    {
        $user = $request->user();
        if (! $user?->isFarmer() && ! $user?->isAdmin()) {
            abort(403, 'Farmer or administrator role required.');
        }

        $query = \App\Models\SensorReading::query()
            ->with(['sensor.field.farm', 'sensor.device'])
            ->orderByDesc('reading_timestamp')
            ->orderByDesc('reading_id');

        if ($user->isFarmer()) {
            $farmerId = $user->farmer()->firstOrFail()->farmer_id;
            $query->whereHas('sensor.field.farm', fn ($q) => $q->where('farmer_id', $farmerId));
        }

        if ($request->filled('sensor_id')) {
            $query->where('sensor_id', (int) $request->query('sensor_id'));
        }

        if ($request->filled('farm_id')) {
            $farmId = (int) $request->query('farm_id');
            $query->whereHas('sensor.field', fn ($q) => $q->where('farm_id', $farmId));
        }

        if ($request->filled('from')) {
            $query->where('reading_timestamp', '>=', Carbon::parse((string) $request->query('from'))->toDateTimeString());
        }

        if ($request->filled('to')) {
            $query->where('reading_timestamp', '<=', Carbon::parse((string) $request->query('to'))->toDateTimeString());
        }

        $filename = $request->filled('sensor_id')
            ? 'agritech_sensor_'.(int) $request->query('sensor_id').'_readings.csv'
            : 'agritech_all_readings.csv';

        return response()->streamDownload(function () use ($query): void {
            $out = fopen('php://output', 'w');
            // UTF-8 BOM so Microsoft Excel renders Arabic farm/field names properly
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, [
                'reading_id',
                'reading_timestamp',
                'farm_name',
                'field_name',
                'device_code',
                'serial_number',
                'sensor_type',
                'temperature_c',
                'air_humidity_percent',
                'soil_humidity_percent',
                'soil_moisture_raw_adc',
                'sync_status',
            ]);

            $query->chunk(250, function ($rows) use ($out): void {
                foreach ($rows as $r) {
                    fputcsv($out, [
                        $r->reading_id,
                        $r->reading_timestamp?->toDateTimeString() ?? '',
                        $r->sensor?->field?->farm?->farm_name ?? '',
                        $r->sensor?->field?->field_name ?? '',
                        $r->sensor?->device?->device_code ?? '',
                        $r->sensor?->serial_number ?? '',
                        $r->sensor?->sensor_type ?? '',
                        $r->temperature ?? '',
                        $r->air_humidity ?? '',
                        $r->soil_humidity ?? '',
                        $r->soil_moisture_raw_adc ?? '',
                        $r->sync_status ?? '',
                    ]);
                }
            });

            fclose($out);
        }, $filename, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    public function latestBySensor(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $latest = $sensor->readings()
            ->orderByDesc('reading_timestamp')
            ->orderByDesc('reading_id')
            ->first();

        return response()->json([
            'success' => true,
            'data' => [
                'sensor' => $sensor->load(['field.farm', 'device']),
                'latest_reading' => $latest,
            ],
        ]);
    }

    public function latestByField(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        $sensors = $field->sensors()
            ->with(['device', 'latestReading'])
            ->orderBy('sensor_id')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $sensors->map(fn (Sensor $sensor): array => [
                'sensor_id' => $sensor->sensor_id,
                'serial_number' => $sensor->serial_number,
                'sensor_type' => $sensor->sensor_type,
                'unit_of_measure' => $sensor->unit_of_measure,
                'status' => $sensor->status,
                'effective_connection_state' => $sensor->effective_connection_state,
                'last_seen_at' => $sensor->last_seen_at?->toIso8601String(),
                'device_id' => $sensor->device_id,
                'device_code' => $sensor->device?->device_code,
                'latest_reading' => $sensor->latestReading,
            ]),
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

        $activeRules = AgriculturalRule::query()
            ->where('is_active', true)
            ->where('validation_status', 'approved')
            ->get()
            ->keyBy('metric_type');

        $latest = $sensors->map(fn (Sensor $sensor): array => [
            'sensor_id' => $sensor->sensor_id,
            'serial_number' => $sensor->serial_number,
            'sensor_type' => $sensor->sensor_type,
            'description' => $sensor->description,
            'unit_of_measure' => $sensor->unit_of_measure,
            'status' => $sensor->status,
            'effective_connection_state' => $sensor->effective_connection_state,
            'device_id' => $sensor->device_id,
            'device_code' => $sensor->device?->device_code,
            'device_status' => $sensor->device?->status,
            'device_last_seen_at' => $sensor->device?->last_seen_at?->toIso8601String(),
            'last_seen_at' => $sensor->last_seen_at?->toIso8601String(),
            'field_id' => $sensor->field_id,
            'field_name' => $sensor->field?->field_name,
            'rules' => [
                'temperature' => $activeRules->get('temperature'),
                'air_humidity' => $activeRules->get('air_humidity'),
                'soil_humidity' => $activeRules->get('soil_humidity'),
            ],
            'latest_reading' => $sensor->readings->first(),
        ]);

        return response()->json([
            'success' => true,
            'data' => $latest,
        ]);
    }
}
