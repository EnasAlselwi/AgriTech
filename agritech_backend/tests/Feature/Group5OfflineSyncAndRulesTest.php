<?php

namespace Tests\Feature;

use App\Models\Disease;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Group5OfflineSyncAndRulesTest extends TestCase
{
    use RefreshDatabase;

    public function test_scenario5_duplicate_event_id_deduplicates_identical_and_rejects_conflicting_payload(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);

        Sanctum::actingAs($farmer->user);
        $deviceId = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-G5-IDEMP',
            'device_name' => 'Idempotency Board',
        ])->assertCreated()->json('data.device_id');

        $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'SNS-DHT-G5',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
        ])->assertCreated();

        Sanctum::actingAs($admin);
        $plainKey = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        // 1. Initial reading succeeds (201)
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-G5',
                'client_event_id' => 'evt-g5-001',
                'temperature_c' => 26.5,
                'air_humidity_percent' => 58.0,
                'reading_timestamp' => '2026-12-15T10:00:00Z',
            ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        // 2. Identical retry deduplicates cleanly (200) without duplicate rows
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-G5',
                'client_event_id' => 'evt-g5-001',
                'temperature_c' => 26.5,
                'air_humidity_percent' => 58.0,
                'reading_timestamp' => '2026-12-15T10:00:00Z',
            ])->assertOk()
            ->assertJsonPath('deduplicated', true);

        $this->assertDatabaseCount('sensor_readings', 1);

        // 3. Reusing same client_event_id with a DIFFERENT payload is rejected (409 Conflict)
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-G5',
                'client_event_id' => 'evt-g5-001',
                'temperature_c' => 33.0,
                'air_humidity_percent' => 40.0,
                'reading_timestamp' => '2026-12-15T10:00:00Z',
            ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        $this->assertDatabaseCount('sensor_readings', 1);

        // 4. Same idempotency + 409 conflict rule on POST /api/v1/diagnoses
        $disease = Disease::query()->create([
            'name_ar' => 'صدأ أوراق البن',
            'name_en' => 'Coffee Leaf Rust',
            'description' => 'Fungal leaf disease',
        ]);

        Sanctum::actingAs($farmer->user);
        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.91,
            'predicted_label' => 'coffee_leaf_rust',
            'client_event_id' => 'diag-evt-001',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.91,
            'predicted_label' => 'coffee_leaf_rust',
            'client_event_id' => 'diag-evt-001',
        ])->assertOk()
            ->assertJsonPath('deduplicated', true);

        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.45,
            'predicted_label' => 'healthy',
            'client_event_id' => 'diag-evt-001',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        $this->assertDatabaseCount('disease_case_logs', 1);
    }

    public function test_dht22_enforces_minimum_sampling_interval_and_yl69_raw_adc_never_triggers_irrigation_rules(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);

        Sanctum::actingAs($farmer->user);
        $deviceId = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-G5-RULES',
        ])->assertCreated()->json('data.device_id');

        $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'DHT22-INT-01',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
        ])->assertCreated();

        $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'YL69-RAW-01',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'ADC (0-4095)',
        ])->assertCreated();

        // When no rules exist, recommendations API explicitly reports missing dependencies
        $this->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.rules_configured_count', 0)
            ->assertJsonPath('meta.has_calibrated_soil_rules', false)
            ->assertJsonPath('meta.calibration_dependencies.0', 'no_approved_agricultural_rules_configured');

        Sanctum::actingAs($admin);
        $plainKey = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        // Uncalibrated soil_moisture_raw_adc rules must be rejected (422)
        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'Unsafe Raw ADC Irrigation',
            'metric_type' => 'soil_moisture_raw_adc',
            'min_threshold' => 2500,
            'max_threshold' => 4095,
        ])->assertUnprocessable();

        // Valid temperature rule succeeds
        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'Coffee Heat Stress Alert',
            'metric_type' => 'temperature',
            'min_threshold' => 34.0,
            'max_threshold' => 60.0,
        ])->assertCreated();

        // First DHT22 reading triggers bilingual recommendation
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-INT-01',
                'client_event_id' => 'evt-dht-t1',
                'temperature_c' => 36.2,
                'air_humidity_percent' => 48.0,
                'reading_timestamp' => '2026-12-15T12:00:00Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 1);

        // Consecutive DHT22 reading < 2 seconds later is rejected (422)
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-INT-01',
                'client_event_id' => 'evt-dht-too-fast',
                'temperature_c' => 36.4,
                'air_humidity_percent' => 47.0,
                'reading_timestamp' => '2026-12-15T12:00:01Z',
            ])->assertUnprocessable();

        // Consecutive DHT22 reading >= 2 seconds later succeeds (201)
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-INT-01',
                'client_event_id' => 'evt-dht-t2',
                'temperature_c' => 25.0,
                'air_humidity_percent' => 60.0,
                'reading_timestamp' => '2026-12-15T12:00:03Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 0);

        // YL-69 raw ADC reading NEVER triggers automatic irrigation recommendations
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'YL69-RAW-01',
                'client_event_id' => 'evt-yl69-raw',
                'soil_moisture_raw_adc' => 3500,
                'reading_timestamp' => '2026-12-15T12:00:05Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 0);

        // Farmer fetches bilingual recommendations with preserved reading_id & timestamps
        Sanctum::actingAs($farmer->user);
        $recRes = $this->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('meta.rules_configured_count', 1);

        $firstRec = $recRes->json('data.0');
        $this->assertNotEmpty($firstRec['recommendation_text_ar']);
        $this->assertNotEmpty($firstRec['recommendation_text_en']);
        $this->assertNotNull($firstRec['reading_id']);
        $this->assertNotNull($firstRec['recommended_at']);
    }
}
