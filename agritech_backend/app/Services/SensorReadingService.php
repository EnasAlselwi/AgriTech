<?php

namespace App\Services;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\SoilSensorCalibration;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class SensorReadingService
{
    public const DHT22_MIN_INTERVAL_SECONDS = 2;

    public const DEFAULT_FARM_TIMEZONE = 'Asia/Aden';

    public function __construct(
        private readonly ?NotificationDispatchService $notifications = null,
    ) {}

    /**
     * Persist a reading idempotently (by client_event_id) with strict sensor-type
     * hardware validation, data quality flags, optional approved YL-69 calibration
     * curve interpolation + depletion calculation, and v1.6 rule evaluation.
     *
     * @param  array<string, mixed>  $payload
     * @return array{reading: SensorReading, deduplicated: bool, recommendations_created: int}
     */
    public function ingestForSensor(Sensor $sensor, array $payload): array
    {
        $normalized = $this->normalizeAndValidateForSensorType($sensor, $payload);

        return DB::transaction(function () use ($sensor, $normalized): array {
            $clientEventId = $normalized['client_event_id'];

            if ($clientEventId !== null) {
                $existing = SensorReading::query()
                    ->where('sensor_id', $sensor->sensor_id)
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

            $derived = $this->deriveQualityAndSoilMetrics($sensor, $normalized);

            $reading = SensorReading::query()->create([
                'sensor_id' => $sensor->sensor_id,
                'temperature' => $normalized['temperature'],
                'air_humidity' => $normalized['air_humidity'],
                'soil_humidity' => $normalized['soil_humidity'],
                'soil_moisture_raw_adc' => $normalized['soil_moisture_raw_adc'],
                'calibration_id' => $derived['calibration_id'],
                'soil_profile_id' => $derived['soil_profile_id'],
                'soil_moisture_vwc_fraction' => $derived['soil_moisture_vwc_fraction'],
                'soil_moisture_depletion_percent' => $derived['soil_moisture_depletion_percent'],
                'data_quality_status' => $derived['data_quality_status'],
                'data_quality_notes' => $derived['data_quality_notes'],
                'firmware_version' => $normalized['firmware_version'],
                'reading_timestamp' => $normalized['reading_timestamp'],
                'sync_status' => $normalized['sync_status'],
                'client_event_id' => $clientEventId,
            ]);

            $now = Carbon::now();
            $sensor->last_seen_at = $now;
            $sensor->connection_state = 'connected';
            $sensor->save();

            $created = $this->evaluateRulesForReading($reading);

            return [
                'reading' => $reading->load('recommendations'),
                'deduplicated' => false,
                'recommendations_created' => $created,
            ];
        });
    }

    /**
     * @param  array<string, mixed>  $normalized
     * @return array{
     *     calibration_id: int|null,
     *     soil_profile_id: int|null,
     *     soil_moisture_vwc_fraction: float|null,
     *     soil_moisture_depletion_percent: float|null,
     *     data_quality_status: string,
     *     data_quality_notes: string|null
     * }
     */
    private function deriveQualityAndSoilMetrics(Sensor $sensor, array $normalized): array
    {
        $type = strtoupper(trim((string) $sensor->sensor_type));
        $result = [
            'calibration_id' => null,
            'soil_profile_id' => null,
            'soil_moisture_vwc_fraction' => null,
            'soil_moisture_depletion_percent' => null,
            'data_quality_status' => 'valid',
            'data_quality_notes' => null,
        ];

        if ($type === 'DHT22') {
            if ($normalized['air_humidity'] !== null && $normalized['air_humidity'] > 80.0) {
                $result['data_quality_status'] = 'suspect';
                $result['data_quality_notes'] = 'DHT22 air_humidity above recommended stable working scope (0-80% RH); temporary drift possible.';
            }

            return $result;
        }

        if ($type !== 'YL-69' || $normalized['soil_moisture_raw_adc'] === null) {
            return $result;
        }

        $rawAdc = (int) $normalized['soil_moisture_raw_adc'];

        /** @var SoilSensorCalibration|null $calibration */
        $calibration = SoilSensorCalibration::query()
            ->with(['points', 'soilProfile'])
            ->where('sensor_id', $sensor->sensor_id)
            ->where('calibration_status', 'approved')
            ->where('is_validated', true)
            ->where('output_type', 'vwc')
            ->where('equation_method', 'piecewise_linear')
            ->orderByDesc('validated_at')
            ->orderByDesc('calibration_id')
            ->first();

        if (! $calibration) {
            $result['data_quality_notes'] = 'calibration_required: raw ADC preserved without percentage or VWC conversion.';

            return $result;
        }

        $profile = $calibration->soilProfile;
        if (
            ! $profile
            || $profile->validation_status !== 'approved'
            || $profile->field_capacity_vwc_fraction === null
            || $profile->permanent_wilting_vwc_fraction === null
            || $profile->field_capacity_vwc_fraction <= $profile->permanent_wilting_vwc_fraction
        ) {
            $result['calibration_id'] = $calibration->calibration_id;
            $result['data_quality_notes'] = 'approved_soil_profile_required: linked farm_soil_profiles row is missing, unapproved, or lacks valid FC/PWP (FC > PWP).';

            return $result;
        }

        $points = $calibration->points->sortBy('raw_adc')->values();
        if ($points->count() < 3) {
            $result['calibration_id'] = $calibration->calibration_id;
            $result['soil_profile_id'] = $profile->soil_profile_id;
            $result['data_quality_status'] = 'suspect';
            $result['data_quality_notes'] = 'calibration_insufficient_points: at least 3 measured points are required for VWC curve.';

            return $result;
        }

        // Verify strict monotonicity of reference VWC vs raw ADC (do not assume slope direction).
        $vwcs = $points->pluck('reference_vwc_fraction')->map(fn ($v) => (float) $v)->all();
        $nonDecreasing = true;
        $nonIncreasing = true;
        for ($i = 1; $i < count($vwcs); $i++) {
            if ($vwcs[$i] < $vwcs[$i - 1]) {
                $nonDecreasing = false;
            }
            if ($vwcs[$i] > $vwcs[$i - 1]) {
                $nonIncreasing = false;
            }
        }
        if (! $nonDecreasing && ! $nonIncreasing) {
            $result['calibration_id'] = $calibration->calibration_id;
            $result['soil_profile_id'] = $profile->soil_profile_id;
            $result['data_quality_status'] = 'suspect';
            $result['data_quality_notes'] = 'calibration_non_monotonic: curve points must be monotonic.';

            return $result;
        }

        $minAdc = (int) $points->first()->raw_adc;
        $maxAdc = (int) $points->last()->raw_adc;
        if ($rawAdc < $minAdc || $rawAdc > $maxAdc) {
            $result['calibration_id'] = $calibration->calibration_id;
            $result['soil_profile_id'] = $profile->soil_profile_id;
            $result['data_quality_status'] = 'suspect';
            $result['data_quality_notes'] = "calibration_status=out_of_range (raw_adc={$rawAdc}, calibrated={$minAdc}..{$maxAdc}); extrapolation disabled.";

            return $result;
        }

        // Piecewise-linear interpolation between neighboring points.
        $vwc = (float) $points->first()->reference_vwc_fraction;
        for ($i = 0; $i < $points->count() - 1; $i++) {
            $p0 = $points[$i];
            $p1 = $points[$i + 1];
            $x0 = (int) $p0->raw_adc;
            $x1 = (int) $p1->raw_adc;
            if ($rawAdc >= $x0 && $rawAdc <= $x1) {
                $y0 = (float) $p0->reference_vwc_fraction;
                $y1 = (float) $p1->reference_vwc_fraction;
                $vwc = $x1 === $x0 ? $y0 : $y0 + (($rawAdc - $x0) / ($x1 - $x0)) * ($y1 - $y0);
                break;
            }
        }

        $fc = (float) $profile->field_capacity_vwc_fraction;
        $pwp = (float) $profile->permanent_wilting_vwc_fraction;
        $depletion = (($fc - $vwc) / ($fc - $pwp)) * 100.0;

        $result['calibration_id'] = $calibration->calibration_id;
        $result['soil_profile_id'] = $profile->soil_profile_id;
        $result['soil_moisture_vwc_fraction'] = round($vwc, 6);

        if ($depletion < 0.0 || $depletion > 100.0) {
            $result['data_quality_status'] = 'suspect';
            $result['data_quality_notes'] = 'depletion_out_of_range ('.round($depletion, 2).'%); review sensor placement, calibration, and FC/PWP profile.';

            return $result;
        }

        $result['soil_moisture_depletion_percent'] = round($depletion, 2);

        return $result;
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array{
     *     temperature: float|null,
     *     air_humidity: float|null,
     *     soil_humidity: float|null,
     *     soil_moisture_raw_adc: int|null,
     *     firmware_version: string|null,
     *     reading_timestamp: string,
     *     sync_status: string,
     *     client_event_id: string|null
     * }
     */
    private function normalizeAndValidateForSensorType(Sensor $sensor, array $payload): array
    {
        $temp = $payload['temperature_c'] ?? $payload['temperature'] ?? null;
        $airHum = $payload['air_humidity_percent'] ?? $payload['air_humidity'] ?? null;
        $soilHum = $payload['soil_humidity'] ?? null;
        $soilAdc = $payload['soil_moisture_raw_adc'] ?? null;

        $tempVal = $temp !== null ? (float) $temp : null;
        $airHumVal = $airHum !== null ? (float) $airHum : null;
        $soilHumVal = $soilHum !== null ? (float) $soilHum : null;
        $soilAdcVal = $soilAdc !== null ? (int) $soilAdc : null;

        $type = strtoupper(trim((string) $sensor->sensor_type));
        $errors = [];

        if ($type === 'DHT22') {
            if ($tempVal === null && $airHumVal === null) {
                $errors['temperature_c'] = ['DHT22 readings require temperature_c or air_humidity_percent.'];
            }
            if ($tempVal !== null && ($tempVal < -40 || $tempVal > 80)) {
                $errors['temperature_c'] = ['DHT22 temperature_c must be between -40 and 80 °C.'];
            }
            if ($airHumVal !== null && ($airHumVal < 0 || $airHumVal > 99.9)) {
                $errors['air_humidity_percent'] = ['DHT22 air_humidity_percent must be between 0 and 99.9 %RH.'];
            }
            if ($soilAdcVal !== null) {
                $errors['soil_moisture_raw_adc'] = ['DHT22 does not measure soil_moisture_raw_adc.'];
            }
        } elseif ($type === 'YL-69') {
            if ($soilAdcVal === null) {
                $errors['soil_moisture_raw_adc'] = ['YL-69 readings require raw integer soil_moisture_raw_adc (0-4095).'];
            } elseif ($soilAdcVal < 0 || $soilAdcVal > 4095) {
                $errors['soil_moisture_raw_adc'] = ['soil_moisture_raw_adc must be between 0 and 4095.'];
            }
            if ($soilHumVal !== null) {
                $errors['soil_humidity'] = ['YL-69 must submit raw ADC values in soil_moisture_raw_adc, not calibrated percentages in soil_humidity.'];
            }
        } else {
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

        $ts = isset($payload['recorded_at']) && $payload['recorded_at'] !== null
            ? Carbon::parse((string) $payload['recorded_at'])->utc()->toDateTimeString()
            : (isset($payload['reading_timestamp']) && $payload['reading_timestamp'] !== null
                ? Carbon::parse((string) $payload['reading_timestamp'])->utc()->toDateTimeString()
                : Carbon::now()->utc()->toDateTimeString());

        $fw = isset($payload['firmware_version']) && trim((string) $payload['firmware_version']) !== ''
            ? trim((string) $payload['firmware_version'])
            : null;

        return [
            'temperature' => $tempVal,
            'air_humidity' => $airHumVal,
            'soil_humidity' => $soilHumVal,
            'soil_moisture_raw_adc' => $soilAdcVal,
            'firmware_version' => $fw,
            'reading_timestamp' => $ts,
            'sync_status' => (string) ($payload['sync_status'] ?? 'synced'),
            'client_event_id' => isset($payload['client_event_id']) && trim((string) $payload['client_event_id']) !== ''
                ? trim((string) $payload['client_event_id'])
                : null,
        ];
    }

    /**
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

    /**
     * Evaluate executable v1.6 agricultural rules (`is_active=1 AND validation_status='approved'`).
     * Produces distinct `diagnosis_text` (what the reading indicates) and
     * `recommendation_text` (what the farmer should do), with full window/source audit fields.
     */
    public function evaluateRulesForReading(SensorReading $reading): int
    {
        $rawAttrs = $reading->getAttributes();
        $metrics = [
            'temperature' => $rawAttrs['temperature'] ?? null,
            'air_humidity' => $rawAttrs['air_humidity'] ?? null,
            'soil_humidity' => $rawAttrs['soil_humidity'] ?? null,
            'soil_moisture_depletion_percent' => $rawAttrs['soil_moisture_depletion_percent'] ?? null,
        ];

        $rules = AgriculturalRule::query()
            ->where('is_active', true)
            ->where('validation_status', 'approved')
            ->orderBy('priority')
            ->orderBy('rule_id')
            ->get();

        $created = 0;
        $triggeredRuleNames = [];
        $readingTsUtc = $reading->reading_timestamp
            ? Carbon::parse($reading->reading_timestamp)->utc()
            : Carbon::now()->utc();

        foreach ($rules as $rule) {
            if ($rule->metric_type === 'soil_moisture_raw_adc') {
                continue;
            }

            if ($rule->requires_soil_profile) {
                $profile = $reading->soilProfile;
                if (! $profile || $profile->validation_status !== 'approved') {
                    continue;
                }
            }

            if ($rule->requires_validated_calibration) {
                $calibration = $reading->calibration;
                if (
                    ! $calibration
                    || $calibration->calibration_status !== 'approved'
                    || ! $calibration->is_validated
                    || $calibration->output_type !== 'vwc'
                ) {
                    continue;
                }
            }

            $metricCol = $rule->metric_type;
            if (! array_key_exists($metricCol, $metrics)) {
                continue;
            }

            $rawValue = $metrics[$metricCol];
            if ($rawValue === null || ! is_numeric($rawValue) || ! is_finite((float) $rawValue)) {
                continue;
            }

            $aggregation = (string) ($rule->aggregation_method ?: 'instant');
            $windowStart = $readingTsUtc->toDateTimeString();
            $windowEnd = $readingTsUtc->toDateTimeString();
            $sampleCount = 1;
            $evalValue = (float) $rawValue;

            if ($aggregation === 'daily_mean') {
                $tz = (string) config('app.farm_timezone', self::DEFAULT_FARM_TIMEZONE);
                $localDayStart = $readingTsUtc->copy()->setTimezone($tz)->startOfDay();
                $localDayEnd = $localDayStart->copy()->endOfDay();
                $windowStart = $localDayStart->copy()->utc()->toDateTimeString();
                $windowEnd = $localDayEnd->copy()->utc()->toDateTimeString();

                $samples = SensorReading::query()
                    ->where('sensor_id', $reading->sensor_id)
                    ->whereBetween('reading_timestamp', [$windowStart, $windowEnd])
                    ->whereNotNull($metricCol)
                    ->where(fn ($q) => $q->whereNull('data_quality_status')->orWhere('data_quality_status', '!=', 'invalid'))
                    ->pluck($metricCol)
                    ->filter(fn ($v) => is_numeric($v) && is_finite((float) $v))
                    ->map(fn ($v) => (float) $v);

                $minSamples = max(1, (int) ($rule->min_sample_count ?? 12));
                if ($samples->count() < $minSamples) {
                    continue;
                }
                $sampleCount = $samples->count();
                $evalValue = round((float) $samples->avg(), 2);
            } elseif ($aggregation === 'rolling_mean') {
                $mins = max(1, (int) ($rule->aggregation_window_minutes ?? 60));
                $windowStart = $readingTsUtc->copy()->subMinutes($mins)->toDateTimeString();
                $windowEnd = $readingTsUtc->toDateTimeString();

                $samples = SensorReading::query()
                    ->where('sensor_id', $reading->sensor_id)
                    ->whereBetween('reading_timestamp', [$windowStart, $windowEnd])
                    ->whereNotNull($metricCol)
                    ->where(fn ($q) => $q->whereNull('data_quality_status')->orWhere('data_quality_status', '!=', 'invalid'))
                    ->pluck($metricCol)
                    ->filter(fn ($v) => is_numeric($v) && is_finite((float) $v))
                    ->map(fn ($v) => (float) $v);

                $minSamples = max(1, (int) ($rule->min_sample_count ?? 1));
                if ($samples->count() < $minSamples) {
                    continue;
                }
                $sampleCount = $samples->count();
                $evalValue = round((float) $samples->avg(), 2);
            }

            if (! $this->matchesRuleCondition($rule, $evalValue)) {
                continue;
            }

            $exists = AgriculturalRecommendation::query()
                ->where('reading_id', $reading->reading_id)
                ->where('rule_id', $rule->rule_id)
                ->exists();

            if ($exists) {
                continue;
            }

            $unit = (string) ($rule->unit ?: ($metricCol === 'temperature' ? '°C' : '%'));
            $diagnosisText = $this->buildDiagnosisText($rule, $evalValue, $unit, $aggregation, $sampleCount, $windowStart, $windowEnd);
            $actionText = trim((string) $rule->recommendation_template_ar);
            if ($actionText === '' || $actionText === $diagnosisText) {
                $actionText = 'مراجعة قراءة الحساس وظروف الحقل مع المختص الزراعي قبل اتخاذ أي إجراء ميداني.';
            }

            $contextParts = array_filter([
                $rule->source_code ? "source={$rule->source_code}" : null,
                $rule->source_page ? "page={$rule->source_page}" : null,
                "aggregation={$aggregation}",
                "samples={$sampleCount}",
            ]);

            AgriculturalRecommendation::query()->create([
                'reading_id' => $reading->reading_id,
                'rule_id' => $rule->rule_id,
                'diagnosis_text' => $diagnosisText,
                'recommendation_text' => $actionText,
                'evaluation_value' => $evalValue,
                'evaluation_unit' => $unit,
                'evaluation_window_start' => $windowStart,
                'evaluation_window_end' => $windowEnd,
                'context_notes' => implode('; ', $contextParts),
                'recommended_at' => Carbon::now()->utc()->toDateTimeString(),
            ]);

            $created++;
            $triggeredRuleNames[] = (string) $rule->rule_name;
        }

        if ($triggeredRuleNames !== [] && $reading->sensor !== null) {
            $dispatcher = $this->notifications ?? app(NotificationDispatchService::class);
            $dispatcher->notifySensorAlertIfAllowed($reading->sensor, $reading, $triggeredRuleNames);
        }

        return $created;
    }

    private function matchesRuleCondition(AgriculturalRule $rule, float $value): bool
    {
        $min = (float) $rule->min_threshold;
        $max = (float) $rule->max_threshold;
        $op = $rule->operator;

        if ($op !== null && trim($op) !== '') {
            return match (trim($op)) {
                '<' => $value < $min,
                '<=' => $value <= $min,
                '>' => $value > $max,
                '>=' => $value >= $min,
                '=' => abs($value - $min) < 0.0001,
                'between' => $value >= $min && $value <= $max,
                'outside_range' => $value < $min || $value > $max,
                default => false,
            };
        }

        $condition = $rule->condition_type ?: 'within_range';

        return match ($condition) {
            'outside_range' => $value < $min || $value > $max,
            'below_min' => $value < $min,
            'above_max' => $value > $max,
            default => $value >= $min && $value <= $max,
        };
    }

    private function buildDiagnosisText(
        AgriculturalRule $rule,
        float $evalValue,
        string $unit,
        string $aggregation,
        int $sampleCount,
        string $windowStart,
        string $windowEnd,
    ): string {
        $metricLabelAr = match ($rule->metric_type) {
            'temperature' => 'درجة حرارة الهواء',
            'air_humidity' => 'رطوبة الهواء',
            'soil_humidity' => 'رطوبة التربة',
            'soil_moisture_depletion_percent' => 'استنزاف الماء المتاح في التربة',
            default => $rule->metric_type,
        };

        $min = (float) $rule->min_threshold;
        $max = (float) $rule->max_threshold;
        $op = trim((string) ($rule->operator ?: ''));
        $conditionDesc = match ($op !== '' ? $op : ($rule->condition_type ?: 'within_range')) {
            '<' => "أقل من الحد الأدنى {$min}{$unit}",
            '<=' => "عند أو أقل من الحد {$min}{$unit}",
            '>' => "أعلى من الحد الأعلى {$max}{$unit}",
            '>=' => "بلغت أو تجاوزت العتبة {$min}{$unit}",
            'below_min' => "أقل من الحد الأدنى {$min}{$unit}",
            'above_max' => "أعلى من الحد الأعلى {$max}{$unit}",
            'outside_range' => $evalValue < $min
                ? "أقل من الحد الأدنى ({$min}{$unit} - {$max}{$unit})"
                : "أعلى من الحد الأعلى ({$min}{$unit} - {$max}{$unit})",
            default => "ضمن نطاق التنبيه ({$min}{$unit} - {$max}{$unit})",
        };

        if ($aggregation === 'daily_mean') {
            return "تشير البيانات إلى أن المتوسط اليومي لقيمة {$metricLabelAr} ({$evalValue}{$unit}) جاء {$conditionDesc} اعتماداً على {$sampleCount} قراءة بين {$windowStart} و{$windowEnd}.";
        }
        if ($aggregation === 'rolling_mean') {
            return "تشير البيانات إلى أن المتوسط المتحرك لقيمة {$metricLabelAr} ({$evalValue}{$unit}) جاء {$conditionDesc} اعتماداً على {$sampleCount} قراءة.";
        }

        return "تشير قراءة {$metricLabelAr} ({$evalValue}{$unit}) إلى أنها {$conditionDesc}.";
    }
}
