<?php

namespace App\Services;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
use App\Models\Sensor;
use App\Models\SensorReading;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class SensorReadingService
{
    public const DHT22_MIN_INTERVAL_SECONDS = 2;

    public function __construct(
        private readonly NotificationDispatchService $notifications,
    ) {}

    /**
     * Validate measurement fields against sensor_type, persist reading idempotently
     * (by client_event_id — rejecting conflicting payload reuse with 409 Conflict),
     * enforce DHT22 2-second hardware minimum interval, update real sensor/device
     * last_seen_at, and evaluate approved agricultural rules.
     *
     * @param  array<string, mixed>  $payload
     * @return array{reading: SensorReading, deduplicated: bool, recommendations_created: int}
     */
    public function ingestForSensor(Sensor $sensor, array $payload): array
    {
        $normalized = $this->normalizeAndValidateForSensorType($sensor, $payload);

        $triggeredRules = [];

        $result = DB::transaction(function () use ($sensor, $normalized, &$triggeredRules): array {
            $clientEventId = $normalized['client_event_id'];

            if ($clientEventId !== null) {
                $existing = SensorReading::query()
                    ->where('client_event_id', $clientEventId)
                    ->first();

                if ($existing) {
                    if (! $this->matchesExistingReadingPayload($existing, $sensor->sensor_id, $normalized)) {
                        throw new HttpResponseException(response()->json([
                            'success' => false,
                            'message' => 'Conflict: client_event_id has already been used with a different reading payload.',
                            'error_code' => 'IDEMPOTENCY_PAYLOAD_CONFLICT',
                        ], 409));
                    }

                    return [
                        'reading' => $existing->load('recommendations'),
                        'deduplicated' => true,
                        'recommendations_created' => 0,
                    ];
                }
            }

            // Enforce DHT22 hardware minimum sampling interval (2 seconds)
            if (strtoupper(trim((string) $sensor->sensor_type)) === 'DHT22') {
                $incomingTs = Carbon::parse($normalized['reading_timestamp']);
                $windowStart = $incomingTs->copy()->subSeconds(self::DHT22_MIN_INTERVAL_SECONDS - 1)->toDateTimeString();
                $windowEnd = $incomingTs->copy()->addSeconds(self::DHT22_MIN_INTERVAL_SECONDS - 1)->toDateTimeString();

                $tooClose = SensorReading::query()
                    ->where('sensor_id', $sensor->sensor_id)
                    ->whereBetween('reading_timestamp', [$windowStart, $windowEnd])
                    ->exists();

                if ($tooClose) {
                    throw ValidationException::withMessages([
                        'reading_timestamp' => [
                            'DHT22 minimum sampling interval is 2 seconds between consecutive readings.',
                        ],
                    ]);
                }
            }

            $reading = SensorReading::query()->create([
                'sensor_id' => $sensor->sensor_id,
                'temperature' => $normalized['temperature'],
                'air_humidity' => $normalized['air_humidity'],
                'soil_humidity' => $normalized['soil_humidity'],
                'soil_moisture_raw_adc' => $normalized['soil_moisture_raw_adc'],
                'reading_timestamp' => $normalized['reading_timestamp'],
                'sync_status' => $normalized['sync_status'],
                'client_event_id' => $clientEventId,
            ]);

            $now = Carbon::now();
            $sensor->last_seen_at = $now;
            $sensor->connection_state = 'connected';
            $sensor->save();

            $evaluation = $this->evaluateRulesWithDetails($reading);
            $triggeredRules = $evaluation['triggered_rules'];

            return [
                'reading' => $reading->load('recommendations'),
                'deduplicated' => false,
                'recommendations_created' => $evaluation['created'],
            ];
        });

        // إرسال تنبيه الحساس بعد إتمام معاملة الحفظ لضمان عدم تأثر القراءة بأي فشل في الإشعار أو FCM
        if (! $result['deduplicated'] && $triggeredRules !== []) {
            $this->notifications->notifySensorAlertIfAllowed(
                $sensor,
                $result['reading'],
                $triggeredRules,
            );
        }

        return $result;
    }

    /**
     * Validates measurement payloads strictly by sensor type while preserving
     * raw YL-69 ADC values without ever converting them to percentages.
     *
     * @param  array<string, mixed>  $payload
     * @return array{
     *     temperature: float|null,
     *     air_humidity: float|null,
     *     soil_humidity: float|null,
     *     soil_moisture_raw_adc: int|null,
     *     reading_timestamp: string,
     *     sync_status: string,
     *     client_event_id: string|null
     * }
     */
    private function normalizeAndValidateForSensorType(Sensor $sensor, array $payload): array
    {
        $temp = $payload['temperature_c'] ?? $payload['temperature'] ?? null;
        $airHum = $payload['air_humidity_percent'] ?? $payload['air_humidity'] ?? null;
        $soilAdc = $payload['soil_moisture_raw_adc'] ?? null;
        $soilHum = $payload['soil_humidity'] ?? null;

        $tempVal = $temp !== null ? (float) $temp : null;
        $airHumVal = $airHum !== null ? (float) $airHum : null;
        $soilAdcVal = $soilAdc !== null ? (int) $soilAdc : null;
        $soilHumVal = $soilHum !== null ? (float) $soilHum : null;

        $type = strtoupper(trim((string) $sensor->sensor_type));
        $errors = [];

        if ($type === 'DHT22') {
            if ($tempVal === null && $airHumVal === null) {
                $errors['temperature_c'] = ['DHT22 readings must include temperature_c and/or air_humidity_percent.'];
            }
            if ($tempVal !== null && ($tempVal < -40.0 || $tempVal > 80.0)) {
                $errors['temperature_c'] = ['DHT22 temperature_c must be between -40 and 80 °C.'];
            }
            if ($airHumVal !== null && ($airHumVal < 0.0 || $airHumVal > 100.0)) {
                $errors['air_humidity_percent'] = ['DHT22 air_humidity_percent must be between 0 and 100%.'];
            }
            if ($soilAdcVal !== null || $soilHumVal !== null) {
                $errors['soil_moisture_raw_adc'] = ['Soil moisture measurements are not valid for a DHT22 sensor.'];
            }
        } elseif ($type === 'YL-69' || $type === 'YL69') {
            if ($soilAdcVal === null) {
                $errors['soil_moisture_raw_adc'] = ['YL-69 readings require raw integer soil_moisture_raw_adc (0-4095). Do not send percentage soil_humidity.'];
            } elseif ($soilAdcVal < 0 || $soilAdcVal > 4095) {
                $errors['soil_moisture_raw_adc'] = ['YL-69 soil_moisture_raw_adc must be an integer between 0 and 4095.'];
            }
            if ($tempVal !== null || $airHumVal !== null) {
                $errors['temperature_c'] = ['Temperature and air humidity measurements are not valid for a YL-69 sensor.'];
            }
            if ($soilHumVal !== null) {
                $errors['soil_humidity'] = ['YL-69 must submit raw ADC values in soil_moisture_raw_adc, not calibrated percentages in soil_humidity.'];
            }
        } else {
            // Legacy/combined types (e.g., DHT22+Soil used in historical tests)
            if ($tempVal === null && $airHumVal === null && $soilHumVal === null && $soilAdcVal === null) {
                $errors['reading'] = ['At least one sensor measurement value is required.'];
            }
            if ($soilAdcVal !== null && ($soilAdcVal < 0 || $soilAdcVal > 4095)) {
                $errors['soil_moisture_raw_adc'] = ['soil_moisture_raw_adc must be between 0 and 4095.'];
            }
        }

        if ($errors !== []) {
            throw ValidationException::withMessages($errors);
        }

        $ts = isset($payload['reading_timestamp']) && $payload['reading_timestamp'] !== null
            ? Carbon::parse((string) $payload['reading_timestamp'])->toDateTimeString()
            : Carbon::now()->toDateTimeString();

        return [
            'temperature' => $tempVal,
            'air_humidity' => $airHumVal,
            'soil_humidity' => $soilHumVal,
            'soil_moisture_raw_adc' => $soilAdcVal,
            'reading_timestamp' => $ts,
            'sync_status' => (string) ($payload['sync_status'] ?? 'synced'),
            'client_event_id' => isset($payload['client_event_id']) && trim((string) $payload['client_event_id']) !== ''
                ? trim((string) $payload['client_event_id'])
                : null,
        ];
    }

    /**
     * Evaluates only approved agricultural rules against valid, calibrated
     * measurements. Uncalibrated YL-69 raw ADC (`soil_moisture_raw_adc`) NEVER
     * triggers automatic irrigation or chemical recommendations.
     */
    public function evaluateRulesForReading(SensorReading $reading): int
    {
        return $this->evaluateRulesWithDetails($reading)['created'];
    }

    /**
     * الوظيفة الأساسية: تقييم القواعد الزراعية المعتمدة على القراءة وإرجاع عدد التوصيات وأسماء القواعد المتجاوزة.
     * المدخلات: نموذج قراءة الحساس SensorReading.
     * المخرجات: مصفوفة تحتوي عدد التوصيات المنشأة وقائمة بأسماء القواعد المتجاوزة.
     *
     * @return array{created: int, triggered_rules: array<int, string>}
     */
    private function evaluateRulesWithDetails(SensorReading $reading): array
    {
        $metrics = [
            'temperature' => $reading->temperature,
            'air_humidity' => $reading->air_humidity,
            // Only calibrated soil_humidity is eligible; raw YL-69 ADC is intentionally excluded.
            'soil_humidity' => $reading->soil_humidity,
        ];

        $rules = AgriculturalRule::query()->get();
        $created = 0;
        $triggeredRules = [];

        foreach ($rules as $rule) {
            if ($rule->metric_type === 'soil_moisture_raw_adc') {
                continue;
            }

            $value = $metrics[$rule->metric_type] ?? null;

            if ($value === null) {
                continue;
            }

            if ($value >= $rule->min_threshold && $value <= $rule->max_threshold) {
                $triggeredRules[] = $rule->rule_name;

                $exists = AgriculturalRecommendation::query()
                    ->where('reading_id', $reading->reading_id)
                    ->where('rule_id', $rule->rule_id)
                    ->exists();

                if (! $exists) {
                    AgriculturalRecommendation::query()->create([
                        'reading_id' => $reading->reading_id,
                        'rule_id' => $rule->rule_id,
                        'recommendation_text' => "Rule '{$rule->rule_name}' triggered for {$rule->metric_type} ({$value}). Manual field verification recommended; no automatic irrigation or chemical prescription is issued.",
                        'recommended_at' => Carbon::now()->toDateTimeString(),
                    ]);
                    $created++;
                }
            }
        }

        return [
            'created' => $created,
            'triggered_rules' => $triggeredRules,
        ];
    }

    /**
     * Checks whether a retried `client_event_id` carries the exact same
     * sensor and measurement payload as the originally stored reading.
     *
     * @param  array<string, mixed>  $normalized
     */
    private function matchesExistingReadingPayload(
        SensorReading $existing,
        int $sensorId,
        array $normalized,
    ): bool {
        if ((int) $existing->sensor_id !== $sensorId) {
            return false;
        }

        if (! $this->nullableFloatEquals($existing->temperature, $normalized['temperature'])) {
            return false;
        }

        if (! $this->nullableFloatEquals($existing->air_humidity, $normalized['air_humidity'])) {
            return false;
        }

        if (! $this->nullableFloatEquals($existing->soil_humidity, $normalized['soil_humidity'])) {
            return false;
        }

        $existingAdc = $existing->soil_moisture_raw_adc !== null ? (int) $existing->soil_moisture_raw_adc : null;
        $incomingAdc = $normalized['soil_moisture_raw_adc'] !== null ? (int) $normalized['soil_moisture_raw_adc'] : null;

        return $existingAdc === $incomingAdc;
    }

    private function nullableFloatEquals(?float $a, ?float $b): bool
    {
        if ($a === null && $b === null) {
            return true;
        }
        if ($a === null || $b === null) {
            return false;
        }

        return abs($a - $b) < 0.0001;
    }
}
