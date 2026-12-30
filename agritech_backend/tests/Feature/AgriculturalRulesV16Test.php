<?php

namespace Tests\Feature;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalReferenceData;
use App\Models\AgriculturalRule;
use App\Models\AgriculturalSource;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\FarmSoilProfile;
use App\Models\Field;
use App\Models\Sensor;
use App\Models\SensorMeasurementSpec;
use App\Models\SoilSensorCalibration;
use App\Models\User;
use App\Services\Esp32AuthService;
use App\Services\SensorReadingService;
use Database\Seeders\AgriculturalReferenceDataSeeder;
use Database\Seeders\AgriculturalRuleSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AgriculturalRulesV16Test extends TestCase
{
    use RefreshDatabase;

    public function test_v16_seeders_are_idempotent_and_api_filters_work(): void
    {
        $this->seed(AgriculturalReferenceDataSeeder::class);
        $this->seed(AgriculturalRuleSeeder::class);
        // Second run must create zero duplicates.
        $this->seed(AgriculturalReferenceDataSeeder::class);
        $this->seed(AgriculturalRuleSeeder::class);

        $this->assertSame(6, AgriculturalSource::query()->count());
        $this->assertSame(4, SensorMeasurementSpec::query()->count());
        $this->assertSame(170, AgriculturalReferenceData::query()->count());
        $this->assertSame(156, AgriculturalReferenceData::query()->where('data_class', 'published_location_observation')->count());
        $this->assertSame(14, AgriculturalReferenceData::query()->where('data_class', '!=', 'published_location_observation')->count());
        $this->assertSame(3, AgriculturalRule::query()->count());
        $this->assertSame(0, AgriculturalRule::query()->where('is_active', true)->count());
        $this->assertSame(0, AgriculturalRule::query()->where('metric_type', 'air_humidity')->count());

        // Legacy views match contract.
        $this->assertCount(0, DB::select('SELECT * FROM v_executable_agricultural_rules'));
        $this->assertCount(170, DB::select('SELECT * FROM v_published_agricultural_reference_data'));

        // Public reference-data query endpoint with filters.
        $this->getJson('/api/v1/agricultural-reference-data?source_code=YE_JAST_COFFEE_SOIL_2024&district=Haraz&cultivar=Tufahi')
            ->assertOk()
            ->assertJsonPath('meta.total', 13);

        $this->getJson('/api/v1/agricultural-rules?crop_type=Coffea')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('meta.executable_count', 0);

        $this->getJson('/api/v1/agricultural-rules?executable_only=1')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    public function test_acceptance_dht22_hardware_limits_quality_flag_and_idempotency(): void
    {
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create(['farmer_id' => $farmer->farmer_id, 'device_code' => 'ESP32-V16-1', 'status' => 'active']);
        $dht = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'DHT22-V16-1',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);
        $key = app(Esp32AuthService::class)->provisionKeyForOwner($farmer->user, $device)['plain_key'];

        // Outside hardware range rejected (>80°C or >99.9%RH)
        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => (string) Str::uuid(),
                'temperature_c' => 85.0,
                'air_humidity_percent' => 50.0,
            ])->assertStatus(422);

        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => (string) Str::uuid(),
                'temperature_c' => 22.0,
                'air_humidity_percent' => 100.0,
            ])->assertStatus(422);

        // Humidity > 80% and <= 99.9% stored as suspect, not discarded
        $evt = (string) Str::uuid();
        $first = $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => $evt,
                'temperature_c' => 22.7,
                'air_humidity_percent' => 88.5,
                'recorded_at' => '2026-12-28T06:00:00Z',
                'firmware_version' => '1.0.0',
            ])->assertCreated()
            ->assertJsonPath('data.data_quality_status', 'suspect')
            ->assertJsonPath('data.soil_humidity', null)
            ->assertJsonPath('data.soil_moisture_raw_adc', null)
            ->assertJsonPath('data.firmware_version', '1.0.0');
        $readingId = $first->json('data.reading_id');

        // Idempotent retry returns same reading_id
        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => $evt,
                'temperature_c' => 22.7,
                'air_humidity_percent' => 88.5,
                'recorded_at' => '2026-12-28T06:00:00Z',
            ])->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.reading_id', $readingId);

        // Conflicting payload with same client_event_id returns 409
        $this->withHeader('X-Device-Key', $key)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => $dht->serial_number,
                'client_event_id' => $evt,
                'temperature_c' => 30.0,
                'air_humidity_percent' => 88.5,
            ])->assertStatus(409);
    }

    public function test_acceptance_yl69_calibration_profile_depletion_and_irrigation_rule(): void
    {
        $this->seed(AgriculturalReferenceDataSeeder::class);
        $this->seed(AgriculturalRuleSeeder::class);

        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create(['farmer_id' => $farmer->farmer_id, 'device_code' => 'ESP32-SOIL-1', 'status' => 'active']);
        $yl69 = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'YL69-V16-1',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'ADC (0-4095)',
            'status' => 'active',
        ]);

        // Approve irrigation rule explicitly for testing gate behavior.
        AgriculturalRule::query()
            ->where('rule_code', 'ARABICA_IRRIGATION_50_MAD')
            ->update(['validation_status' => 'approved', 'is_active' => true]);

        $service = app(SensorReadingService::class);

        // Uncalibrated reading -> raw preserved, NO VWC, NO depletion, NO recommendation
        $uncal = $service->ingestForSensor($yl69, [
            'client_event_id' => 'yl69-uncal-1',
            'soil_moisture_raw_adc' => 2500,
            'recorded_at' => '2026-12-28T07:00:00Z',
        ]);
        $this->assertNull($uncal['reading']->soil_moisture_vwc_fraction);
        $this->assertNull($uncal['reading']->soil_moisture_depletion_percent);
        $this->assertNull($uncal['reading']->soil_humidity);
        $this->assertSame(0, $uncal['recommendations_created']);

        // Create soil profile & 3-point calibration as DRAFT/PENDING -> still no VWC/depletion
        Sanctum::actingAs($admin);
        $profileId = $this->postJson("/api/v1/admin/farms/{$farm->farm_id}/soil-profiles", [
            'profile_name' => 'Haraz Terrace Horizon A',
            'soil_texture' => 'Sandy loam',
            'sample_depth_top_cm' => 0,
            'sample_depth_bottom_cm' => 20,
            'bulk_density_g_cm3' => 1.35,
            'field_capacity_vwc_fraction' => 0.30,
            'field_capacity_method' => 'Pressure plate -33 kPa',
            'field_capacity_pressure_kpa' => -33,
            'permanent_wilting_vwc_fraction' => 0.10,
            'permanent_wilting_method' => 'Pressure membrane -1500 kPa',
            'permanent_wilting_pressure_kpa' => -1500,
        ])->assertCreated()->json('data.soil_profile_id');

        $calId = $this->postJson("/api/v1/admin/sensors/{$yl69->sensor_id}/calibrations", [
            'soil_profile_id' => $profileId,
            'calibration_method' => 'Gravimetric 3-point curve',
            'output_type' => 'vwc',
            'equation_method' => 'piecewise_linear',
            'points' => [
                ['raw_adc' => 1000, 'reference_vwc_fraction' => 0.30, 'reference_method' => 'gravimetric'],
                ['raw_adc' => 2000, 'reference_vwc_fraction' => 0.20, 'reference_method' => 'gravimetric'],
                ['raw_adc' => 3000, 'reference_vwc_fraction' => 0.10, 'reference_method' => 'gravimetric'],
            ],
        ])->assertCreated()->json('data.calibration_id');

        // Unapproved calibration/profile must not compute VWC
        $pending = $service->ingestForSensor($yl69, [
            'client_event_id' => 'yl69-pending-1',
            'soil_moisture_raw_adc' => 2000,
            'recorded_at' => '2026-12-28T07:05:00Z',
        ]);
        $this->assertNull($pending['reading']->soil_moisture_vwc_fraction);
        $this->assertSame(0, $pending['recommendations_created']);

        // Approve profile first, then calibration (with reviewer identity/timestamp)
        $this->patchJson("/api/v1/admin/soil-profiles/{$profileId}/review", [
            'validation_status' => 'approved',
        ])->assertOk()->assertJsonPath('data.validation_status', 'approved');

        $this->patchJson("/api/v1/admin/calibrations/{$calId}/review", [
            'calibration_status' => 'approved',
        ])->assertOk()->assertJsonPath('data.calibration_status', 'approved');

        // Out-of-calibration-range ADC (3500 > 3000) -> NO extrapolation, NO VWC
        $oor = $service->ingestForSensor($yl69, [
            'client_event_id' => 'yl69-oor-1',
            'soil_moisture_raw_adc' => 3500,
            'recorded_at' => '2026-12-28T07:10:00Z',
        ]);
        $this->assertNull($oor['reading']->soil_moisture_vwc_fraction);
        $this->assertNull($oor['reading']->soil_moisture_depletion_percent);
        $this->assertSame('suspect', $oor['reading']->data_quality_status);
        $this->assertSame(0, $oor['recommendations_created']);

        // Approved in-range ADC (2200 -> linear interp between 2000/0.20 and 3000/0.10 = 0.18 VWC)
        // depletion = (0.30 - 0.18) / (0.30 - 0.10) * 100 = 60.0% (>= 50% MAD!)
        $inRange = $service->ingestForSensor($yl69, [
            'client_event_id' => 'yl69-cal-1',
            'soil_moisture_raw_adc' => 2200,
            'recorded_at' => '2026-12-28T07:15:00Z',
        ]);
        $this->assertEqualsWithDelta(0.18, $inRange['reading']->soil_moisture_vwc_fraction, 0.0001);
        $this->assertEqualsWithDelta(60.0, $inRange['reading']->soil_moisture_depletion_percent, 0.01);
        $this->assertSame($profileId, $inRange['reading']->soil_profile_id);
        $this->assertSame($calId, $inRange['reading']->calibration_id);
        $this->assertSame(1, $inRange['recommendations_created']);

        $rec = AgriculturalRecommendation::query()->where('reading_id', $inRange['reading']->reading_id)->firstOrFail();
        $this->assertEqualsWithDelta(60.0, $rec->evaluation_value, 0.01);
        $this->assertSame('%', $rec->evaluation_unit);
        $this->assertNotSame($rec->diagnosis_text, $rec->recommendation_text);
        $this->assertStringContainsString('UCDA_ARABICA_HANDBOOK_2019', (string) $rec->context_notes);

        // Read endpoints return profile, calibration, and reading recommendations
        Sanctum::actingAs($farmer->user);
        $this->getJson("/api/v1/farms/{$farm->farm_id}/soil-profiles")->assertOk()->assertJsonCount(1, 'data');
        $this->getJson("/api/v1/sensors/{$yl69->sensor_id}/calibrations")->assertOk()->assertJsonPath('meta.has_approved_vwc_calibration', true);
        $this->getJson("/api/v1/sensor-readings/{$inRange['reading']->reading_id}/recommendations")->assertOk()->assertJsonCount(1, 'data');

        // Re-evaluation does not duplicate
        $this->assertSame(0, $service->evaluateRulesForReading($inRange['reading']));
    }

    public function test_acceptance_daily_mean_temperature_rule_requires_12_samples_and_uses_daily_mean(): void
    {
        $this->seed(AgriculturalReferenceDataSeeder::class);
        $this->seed(AgriculturalRuleSeeder::class);

        AgriculturalRule::query()
            ->where('rule_code', 'ARABICA_TEMP_ABOVE_24C')
            ->update(['validation_status' => 'approved', 'is_active' => true]);

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create(['farmer_id' => $farmer->farmer_id, 'device_code' => 'ESP32-DM-1', 'status' => 'active']);
        $dht = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'DHT22-DM-1',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);

        $service = app(SensorReadingService::class);
        // First 11 hot samples (>24°C) must NOT trigger because min_sample_count=12
        for ($i = 0; $i < 11; $i++) {
            $res = $service->ingestForSensor($dht, [
                'client_event_id' => "dm-{$i}",
                'temperature_c' => 26.0,
                'air_humidity_percent' => 50.0,
                'recorded_at' => sprintf('2026-12-28T%02d:00:00Z', $i),
            ]);
            $this->assertSame(0, $res['recommendations_created']);
        }

        // 12th sample completes daily window; mean = 26.0°C > 24.0°C -> triggers ONCE with window audit fields!
        $twelfth = $service->ingestForSensor($dht, [
            'client_event_id' => 'dm-11',
            'temperature_c' => 26.0,
            'air_humidity_percent' => 50.0,
            'reading_timestamp' => '2026-12-28 11:00:00',
        ]);
        $this->assertSame(1, $twelfth['recommendations_created']);
        $rec = AgriculturalRecommendation::query()->where('reading_id', $twelfth['reading']->reading_id)->firstOrFail();
        $this->assertEqualsWithDelta(26.0, $rec->evaluation_value, 0.01);
        $this->assertSame('°C', $rec->evaluation_unit);
        $this->assertNotNull($rec->evaluation_window_start);
        $this->assertNotNull($rec->evaluation_window_end);
        $this->assertNotSame($rec->diagnosis_text, $rec->recommendation_text);
        $this->assertStringContainsString('12 قراءة', (string) $rec->diagnosis_text);
        $this->assertStringContainsString('UCDA_ARABICA_HANDBOOK_2019', (string) $rec->context_notes);
    }
}
