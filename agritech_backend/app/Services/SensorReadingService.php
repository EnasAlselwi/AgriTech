<?php

namespace App\Services;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
use App\Models\Sensor;
use App\Models\SensorReading;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class SensorReadingService
{
    /**
     * Persist a reading idempotently (by client_event_id) and evaluate all matching agricultural rules.
     *
     * @param  array<string, mixed>  $payload
     * @return array{reading: SensorReading, deduplicated: bool, recommendations_created: int}
     */
    public function ingestForSensor(Sensor $sensor, array $payload): array
    {
        return DB::transaction(function () use ($sensor, $payload): array {
            $clientEventId = $payload['client_event_id'] ?? null;

            if ($clientEventId !== null) {
                $existing = SensorReading::query()
                    ->where('client_event_id', $clientEventId)
                    ->first();

                if ($existing) {
                    return [
                        'reading' => $existing->load('recommendations'),
                        'deduplicated' => true,
                        'recommendations_created' => 0,
                    ];
                }
            }

            $reading = SensorReading::query()->create([
                'sensor_id' => $sensor->sensor_id,
                'temperature' => $payload['temperature'] ?? null,
                'air_humidity' => $payload['air_humidity'] ?? null,
                'soil_humidity' => $payload['soil_humidity'] ?? null,
                'reading_timestamp' => $payload['reading_timestamp'] ?? Carbon::now()->toDateTimeString(),
                'sync_status' => $payload['sync_status'] ?? 'synced',
                'client_event_id' => $clientEventId,
            ]);

            $created = $this->evaluateRulesForReading($reading);

            return [
                'reading' => $reading->load('recommendations'),
                'deduplicated' => false,
                'recommendations_created' => $created,
            ];
        });
    }

    public function evaluateRulesForReading(SensorReading $reading): int
    {
        $metrics = [
            'temperature' => $reading->temperature,
            'air_humidity' => $reading->air_humidity,
            'soil_humidity' => $reading->soil_humidity,
        ];

        $rules = AgriculturalRule::query()->get();
        $created = 0;

        foreach ($rules as $rule) {
            $value = $metrics[$rule->metric_type] ?? null;

            if ($value === null) {
                continue;
            }

            if ($value >= $rule->min_threshold && $value <= $rule->max_threshold) {
                $exists = AgriculturalRecommendation::query()
                    ->where('reading_id', $reading->reading_id)
                    ->where('rule_id', $rule->rule_id)
                    ->exists();

                if (! $exists) {
                    AgriculturalRecommendation::query()->create([
                        'reading_id' => $reading->reading_id,
                        'rule_id' => $rule->rule_id,
                        'recommendation_text' => "Rule '{$rule->rule_name}' triggered for {$rule->metric_type} ({$value}).",
                        'recommended_at' => Carbon::now()->toDateTimeString(),
                    ]);
                    $created++;
                }
            }
        }

        return $created;
    }
}
