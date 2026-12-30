<?php

namespace Tests\Feature;

use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Sensor;
use App\Models\User;
use App\Services\Esp32AuthService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class FarmSensorsAndRecommendationsConsistencyTest extends TestCase
{
    use RefreshDatabase;

    public function test_farms_latest_readings_and_recommendations_stay_consistent_and_isolated(): void
    {
        $owner = User::query()->create([
            'username' => 'owner_u',
            'first_name' => 'Owner',
            'last_name' => 'Farmer',
            'email' => 'owner.cons@test.local',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $ownerFarmer = Farmer::query()->create(['user_id' => $owner->user_id, 'full_name' => 'Owner Farmer']);
        $farm = Farm::factory()->create(['farmer_id' => $ownerFarmer->farmer_id, 'farm_name' => 'Valley Farm']);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id, 'field_name' => 'Field A']);
        $device = Esp32Device::query()->create([
            'farmer_id' => $ownerFarmer->farmer_id,
            'device_code' => 'ESP32-CONS-1',
            'status' => 'active',
            'connection_state' => 'not_connected',
        ]);
        $dht = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'DHT22-C1',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);
        $soil = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'YL69-C1',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'ADC (0-4095)',
            'status' => 'active',
        ]);

        // Another farmer for isolation verification
        $other = User::query()->create([
            'username' => 'other_u',
            'first_name' => 'Other',
            'last_name' => 'Farmer',
            'email' => 'other.cons@test.local',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $otherFarmer = Farmer::query()->create(['user_id' => $other->user_id, 'full_name' => 'Other Farmer']);
        Farm::factory()->create(['farmer_id' => $otherFarmer->farmer_id, 'farm_name' => 'Other Farm']);

        $ownerToken = $owner->createToken('owner')->plainTextToken;
        $otherToken = $other->createToken('other')->plainTextToken;

        // 1. GET /api/v1/farms eager-loads fields.sensors.device & latestReading (no sensors leaked to other farmer)
        $this->withToken($ownerToken)
            ->getJson('/api/v1/farms')
            ->assertOk()
            ->assertJsonCount(2, 'data.0.fields.0.sensors')
            ->assertJsonPath('data.0.fields.0.sensors.0.serial_number', 'DHT22-C1')
            ->assertJsonPath('data.0.fields.0.sensors.0.effective_connection_state', 'not_connected')
            ->assertJsonPath('data.0.fields.0.sensors.1.serial_number', 'YL69-C1');

        $this->app['auth']->forgetGuards();
        $this->withToken($otherToken)
            ->getJson('/api/v1/farms')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.farm_name', 'Other Farm');

        $this->app['auth']->forgetGuards();
        $key = app(Esp32AuthService::class)->provisionKeyForOwner($owner, $device)['plain_key'];

        // 2. With zero agricultural_rules, readings are stored and ZERO recommendations are fabricated
        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => 'c-dht-1',
                'temperature_c' => 33.5,
                'air_humidity_percent' => 30.0,
            ])
            ->assertCreated()
            ->assertJsonPath('recommendations_created', 0);

        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $soil->serial_number,
                'client_event_id' => 'c-soil-1',
                'soil_moisture_raw_adc' => 4095,
            ])
            ->assertCreated()
            ->assertJsonPath('recommendations_created', 0)
            ->assertJsonPath('data.soil_humidity', null);

        // 3. latestByFarm reports real effective_connection_state, device_code, and readings
        $this->withToken($ownerToken)
            ->getJson("/api/v1/farms/{$farm->farm_id}/readings/latest")
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.effective_connection_state', 'connected')
            ->assertJsonPath('data.0.device_code', 'ESP32-CONS-1')
            ->assertJsonPath('data.0.latest_reading.temperature', 33.5)
            ->assertJsonPath('data.1.latest_reading.soil_moisture_raw_adc', 4095);

        $this->withToken($ownerToken)
            ->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.total', 0);

        // 4. Activating DHT22 rules triggers real recommendations on subsequent readings;
        //    YL-69 raw ADC is never evaluated as percentage.
        AgriculturalRule::query()->create([
            'rule_name' => 'Coffee Temp Range',
            'metric_type' => 'temperature',
            'min_threshold' => 15.0,
            'max_threshold' => 28.0,
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
        ]);
        AgriculturalRule::query()->create([
            'rule_name' => 'Coffee Soil Pct Rule',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 30.0,
            'max_threshold' => 70.0,
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
        ]);

        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => 'c-dht-2',
                'temperature_c' => 34.0,
                'air_humidity_percent' => 50.0,
                'reading_timestamp' => now()->addSeconds(10)->toDateTimeString(),
            ])
            ->assertCreated()
            ->assertJsonPath('recommendations_created', 1);

        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $soil->serial_number,
                'client_event_id' => 'c-soil-2',
                'soil_moisture_raw_adc' => 4095,
                'reading_timestamp' => now()->addSeconds(10)->toDateTimeString(),
            ])
            ->assertCreated()
            ->assertJsonPath('recommendations_created', 0);

        $this->withToken($ownerToken)
            ->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.rule.rule_name', 'Coffee Temp Range')
            ->assertJsonPath('data.0.reading.sensor.field.field_name', 'Field A');
    }

    public function test_agricultural_rule_seeder_is_idempotent_and_keeps_unvalidated_rules_inactive(): void
    {
        $this->seed(\Database\Seeders\AgriculturalReferenceDataSeeder::class);
        $this->seed(\Database\Seeders\AgriculturalReferenceDataSeeder::class);
        $this->seed(\Database\Seeders\AgriculturalRuleSeeder::class);
        $this->seed(\Database\Seeders\AgriculturalRuleSeeder::class);

        $this->assertSame(6, \App\Models\AgriculturalSource::query()->count());
        $this->assertSame(4, \App\Models\SensorMeasurementSpec::query()->count());
        $this->assertSame(170, \App\Models\AgriculturalReferenceData::query()->count());
        $this->assertSame(3, AgriculturalRule::query()->count());
        $this->assertSame(0, AgriculturalRule::query()->where('is_active', true)->count());
        $this->assertSame(0, AgriculturalRule::query()->where('metric_type', 'air_humidity')->count());

        $this->getJson('/api/v1/agricultural-rules')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('meta.executable_count', 0);

        $this->getJson('/api/v1/agricultural-rules?executable_only=1')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create([
            'farmer_id' => $farmer->farmer_id,
            'device_code' => 'ESP32-SEED-1',
            'status' => 'active',
        ]);
        $dht = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'DHT22-S1',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);

        $service = app(\App\Services\SensorReadingService::class);
        $res = $service->ingestForSensor($dht, [
            'client_event_id' => 'seed-unvalidated-dht',
            'temperature_c' => 33.0,
            'air_humidity_percent' => 88.0,
            'reading_timestamp' => '2026-12-28 08:00:00',
        ]);
        $this->assertSame(0, $res['recommendations_created']);
        $this->assertSame('suspect', $res['reading']->data_quality_status); // >80% RH suspect flag
    }

    public function test_rule_evaluation_covers_high_low_calibrated_soil_invalid_inactive_dedup_and_cross_farm_isolation(): void
    {
        $tempRule = AgriculturalRule::query()->create([
            'rule_name' => 'Test Coffee Temp Range',
            'metric_type' => 'temperature',
            'min_threshold' => 15.0,
            'max_threshold' => 28.0,
            'unit' => '°C',
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
            'recommendation_template_ar' => 'مراجعة الظل وتهوية الحقل والتحقق من متوسط الحرارة اليومي.',
        ]);
        $airRule = AgriculturalRule::query()->create([
            'rule_name' => 'Test Coffee Air Humidity Range',
            'metric_type' => 'air_humidity',
            'min_threshold' => 40.0,
            'max_threshold' => 80.0,
            'unit' => '%',
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
            'recommendation_template_ar' => 'مراجعة التهوية بين أشجار البن وفحص الأوراق ميدانياً.',
        ]);
        $soilRule = AgriculturalRule::query()->create([
            'rule_name' => 'Test Coffee Soil Pct Range',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 30.0,
            'max_threshold' => 70.0,
            'unit' => '%',
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
            'recommendation_template_ar' => 'إجراء تقييم ميداني لرطوبة التربة قبل تشغيل الري.',
        ]);

        $farmerA = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id, 'farm_name' => 'Farm A']);
        $fieldA = Field::factory()->create(['farm_id' => $farmA->farm_id, 'field_name' => 'Field A']);
        $deviceA = Esp32Device::query()->create([
            'farmer_id' => $farmerA->farmer_id,
            'device_code' => 'ESP32-ISO-A',
            'status' => 'active',
        ]);
        $dhtA = Sensor::query()->create([
            'field_id' => $fieldA->field_id,
            'device_id' => $deviceA->device_id,
            'serial_number' => 'DHT22-A',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);
        $yl69A = Sensor::query()->create([
            'field_id' => $fieldA->field_id,
            'device_id' => $deviceA->device_id,
            'serial_number' => 'YL69-A',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'ADC (0-4095)',
            'status' => 'active',
        ]);
        $calSoilA = Sensor::query()->create([
            'field_id' => $fieldA->field_id,
            'device_id' => $deviceA->device_id,
            'serial_number' => 'SOIL-CAL-A',
            'sensor_type' => 'CalibratedSoil',
            'unit_of_measure' => '%',
            'status' => 'active',
        ]);

        $farmerB = Farmer::factory()->create();
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id, 'farm_name' => 'Farm B']);
        $fieldB = Field::factory()->create(['farm_id' => $farmB->farm_id, 'field_name' => 'Field B']);
        $deviceB = Esp32Device::query()->create([
            'farmer_id' => $farmerB->farmer_id,
            'device_code' => 'ESP32-ISO-B',
            'status' => 'active',
        ]);
        $dhtB = Sensor::query()->create([
            'field_id' => $fieldB->field_id,
            'device_id' => $deviceB->device_id,
            'serial_number' => 'DHT22-B',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);

        $service = app(\App\Services\SensorReadingService::class);

        // High temperature only -> distinct diagnosis vs recommendation action
        $highTemp = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-temp-high',
            'temperature_c' => 31.5,
            'air_humidity_percent' => 55.0,
            'reading_timestamp' => '2026-12-28 09:00:00',
        ]);
        $this->assertSame(1, $highTemp['recommendations_created']);
        $highRec = $highTemp['reading']->recommendations->first();
        $this->assertSame($tempRule->rule_id, $highRec->rule_id);
        $this->assertStringContainsString('أعلى من الحد الأعلى', $highRec->diagnosis_text);
        $this->assertNotSame($highRec->diagnosis_text, $highRec->recommendation_text);
        $this->assertSame('مراجعة الظل وتهوية الحقل والتحقق من متوسط الحرارة اليومي.', $highRec->recommendation_text);

        // Low temperature only
        $lowTemp = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-temp-low',
            'temperature_c' => 11.2,
            'air_humidity_percent' => 55.0,
            'reading_timestamp' => '2026-12-28 09:01:00',
        ]);
        $this->assertSame(1, $lowTemp['recommendations_created']);
        $this->assertSame($tempRule->rule_id, $lowTemp['reading']->recommendations->first()->rule_id);
        $this->assertStringContainsString('أقل من الحد الأدنى', $lowTemp['reading']->recommendations->first()->diagnosis_text);

        // High air humidity only
        $highAir = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-air-high',
            'temperature_c' => 22.0,
            'air_humidity_percent' => 86.0,
            'reading_timestamp' => '2026-12-28 09:02:00',
        ]);
        $this->assertSame(1, $highAir['recommendations_created']);
        $this->assertSame($airRule->rule_id, $highAir['reading']->recommendations->first()->rule_id);
        $this->assertStringContainsString('أعلى من الحد الأعلى', $highAir['reading']->recommendations->first()->diagnosis_text);

        // Low air humidity only
        $lowAir = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-air-low',
            'temperature_c' => 22.0,
            'air_humidity_percent' => 32.0,
            'reading_timestamp' => '2026-12-28 09:03:00',
        ]);
        $this->assertSame(1, $lowAir['recommendations_created']);
        $this->assertSame($airRule->rule_id, $lowAir['reading']->recommendations->first()->rule_id);
        $this->assertStringContainsString('أقل من الحد الأدنى', $lowAir['reading']->recommendations->first()->diagnosis_text);

        // Calibrated soil moisture % outside 30-70%
        $lowSoil = $service->ingestForSensor($calSoilA, [
            'client_event_id' => 'cov-soil-cal-low',
            'soil_humidity' => 22.0,
            'reading_timestamp' => '2026-12-28 09:04:00',
        ]);
        $this->assertSame(1, $lowSoil['recommendations_created']);
        $this->assertSame($soilRule->rule_id, $lowSoil['reading']->recommendations->first()->rule_id);
        $this->assertStringContainsString('أقل من الحد الأدنى', $lowSoil['reading']->recommendations->first()->diagnosis_text);

        // Raw ADC YL-69 -> 0 recs even when matching a soil_moisture_raw_adc rule
        AgriculturalRule::query()->create([
            'rule_name' => 'Raw ADC Guard Test',
            'metric_type' => 'soil_moisture_raw_adc',
            'min_threshold' => 100.0,
            'max_threshold' => 3000.0,
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
        ]);
        $rawAdc = $service->ingestForSensor($yl69A, [
            'client_event_id' => 'cov-soil-raw-skip',
            'soil_moisture_raw_adc' => 4095,
            'reading_timestamp' => '2026-12-28 09:05:00',
        ]);
        $this->assertSame(0, $rawAdc['recommendations_created']);

        // Normal readings across all metrics -> 0 recs
        $normalDht = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-dht-normal',
            'temperature_c' => 21.0,
            'air_humidity_percent' => 60.0,
            'reading_timestamp' => '2026-12-28 09:06:00',
        ]);
        $normalSoil = $service->ingestForSensor($calSoilA, [
            'client_event_id' => 'cov-soil-normal',
            'soil_humidity' => 50.0,
            'reading_timestamp' => '2026-12-28 09:06:00',
        ]);
        $this->assertSame(0, $normalDht['recommendations_created']);
        $this->assertSame(0, $normalSoil['recommendations_created']);

        // Missing/null and NAN readings -> 0 recs (no crash)
        $nullReading = \App\Models\SensorReading::query()->create([
            'sensor_id' => $dhtA->sensor_id,
            'temperature' => null,
            'air_humidity' => null,
            'soil_humidity' => null,
            'reading_timestamp' => '2026-12-28 09:07:00',
            'sync_status' => 'synced',
        ]);
        $this->assertSame(0, $service->evaluateRulesForReading($nullReading));

        $nanReading = new \App\Models\SensorReading([
            'sensor_id' => $dhtA->sensor_id,
            'temperature' => NAN,
            'air_humidity' => INF,
            'soil_humidity' => -INF,
        ]);
        $this->assertSame(0, $service->evaluateRulesForReading($nanReading));

        // Inactive rule -> 0 recs
        $tempRule->update(['is_active' => false]);
        $inactiveTemp = $service->ingestForSensor($dhtA, [
            'client_event_id' => 'cov-temp-inactive',
            'temperature_c' => 45.0,
            'air_humidity_percent' => 55.0,
            'reading_timestamp' => '2026-12-28 09:08:00',
        ]);
        $this->assertSame(0, $inactiveTemp['recommendations_created']);
        $tempRule->update(['is_active' => true]);

        // Deduplication on re-evaluation
        $this->assertSame(0, $service->evaluateRulesForReading($highTemp['reading']));

        // Farm B breached reading must NOT appear under Farm A
        $farmBRec = $service->ingestForSensor($dhtB, [
            'client_event_id' => 'cov-farmb-breach',
            'temperature_c' => 35.0,
            'air_humidity_percent' => 55.0,
            'reading_timestamp' => '2026-12-28 09:09:00',
        ]);
        $this->assertSame(1, $farmBRec['recommendations_created']);

        $tokenA = $farmerA->user->createToken('farmA')->plainTextToken;
        $respA = $this->withToken($tokenA)
            ->getJson("/api/v1/farms/{$farmA->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.total', 5);

        $farmIds = collect($respA->json('data'))
            ->pluck('reading.sensor.field.farm_id')
            ->unique()
            ->values()
            ->all();
        $this->assertSame([$farmA->farm_id], $farmIds);
        foreach ($respA->json('data') as $recRow) {
            $this->assertNotNull($recRow['reading_id']);
            $this->assertNotNull($recRow['rule_id']);
            $this->assertNotNull($recRow['reading']['sensor_id']);
            $this->assertNotNull($recRow['reading']['sensor']['field_id']);
        }

        // Cross-farm access denied
        $this->withToken($tokenA)
            ->getJson("/api/v1/farms/{$farmB->farm_id}/recommendations")
            ->assertForbidden();
    }
}
