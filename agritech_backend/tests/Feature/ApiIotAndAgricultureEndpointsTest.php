<?php

namespace Tests\Feature;

use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ApiIotAndAgricultureEndpointsTest extends TestCase
{
    use RefreshDatabase;

    public function test_esp32_key_issuance_sensor_registration_ingestion_dedup_and_recommendations(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $otherFarmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);

        // Admin creates ESP32 board, issues key, and defines two matching rules
        Sanctum::actingAs($admin);
        $deviceId = $this->postJson('/api/v1/admin/devices', [
            'device_code' => 'ESP32-BOARD-01',
            'device_name' => 'Main Controller',
        ])->assertCreated()->json('data.device_id');

        $keyRes = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys")
            ->assertCreated();
        $plainKey = $keyRes->json('data.plain_key');
        $keyId = $keyRes->json('data.key_id');

        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'Heat Stress',
            'metric_type' => 'temperature',
            'min_threshold' => 35,
            'max_threshold' => 60,
            'validation_status' => 'approved',
            'is_active' => true,
        ])->assertCreated();

        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'Dry Soil',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 0,
            'max_threshold' => 25,
            'validation_status' => 'approved',
            'is_active' => true,
        ])->assertCreated();

        // Farmer registers sensor under owned field + ESP32 board
        Sanctum::actingAs($farmer->user);
        $sensorId = $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'SNS-DHT-100',
            'sensor_type' => 'DHT22+Soil',
            'unit_of_measure' => 'C/%',
        ])->assertCreated()->json('data.sensor_id');

        // ESP32 ingests reading matching BOTH rules (no Sanctum token, uses X-Device-Key)
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-100',
                'client_event_id' => 'evt-api-001',
                'temperature' => 40.5,
                'air_humidity' => 30.0,
                'soil_humidity' => 15.0,
            ])->assertCreated()
            ->assertJsonPath('deduplicated', false)
            ->assertJsonPath('recommendations_created', 2);

        // Retrying same client_event_id deduplicates cleanly without duplicate recommendations
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-100',
                'client_event_id' => 'evt-api-001',
                'temperature' => 40.5,
                'air_humidity' => 30.0,
                'soil_humidity' => 15.0,
            ])->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('recommendations_created', 0);

        // Farmer views reading history, latest farm readings, and farm recommendations
        Sanctum::actingAs($farmer->user);
        $this->getJson("/api/v1/sensors/{$sensorId}/readings")
            ->assertOk()
            ->assertJsonPath('meta.total', 1);

        $this->getJson("/api/v1/farms/{$farm->farm_id}/readings/latest")
            ->assertOk()
            ->assertJsonPath('data.0.serial_number', 'SNS-DHT-100');

        $this->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")
            ->assertOk()
            ->assertJsonPath('meta.total', 2);

        // Other farmer cannot access readings or recommendations
        Sanctum::actingAs($otherFarmer->user);
        $this->getJson("/api/v1/sensors/{$sensorId}/readings")->assertForbidden();
        $this->getJson("/api/v1/farms/{$farm->farm_id}/recommendations")->assertForbidden();

        // Revoking key immediately blocks subsequent ingestion
        Sanctum::actingAs($admin);
        $this->deleteJson("/api/v1/admin/device-keys/{$keyId}")->assertOk();

        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT-100',
                'client_event_id' => 'evt-api-002',
                'temperature' => 28.0,
            ])->assertForbidden();
    }

    public function test_references_diseases_treatments_and_diagnosis_history_endpoints(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        Sanctum::actingAs($admin);

        // reference_type = 'rule' must be rejected (v6)
        $this->postJson('/api/v1/admin/references', [
            'title' => 'Invalid Rule Ref',
            'reference_type' => 'rule',
        ])->assertUnprocessable();

        $refId = $this->postJson('/api/v1/admin/references', [
            'title' => 'FAO Coffee Rust Manual',
            'publisher' => 'FAO',
            'publication_year' => 2024,
            'reference_type' => 'disease',
        ])->assertCreated()->json('data.reference_id');

        $diseaseId = $this->postJson('/api/v1/admin/diseases', [
            'name_ar' => 'صدأ أوراق البن',
            'name_en' => 'Coffee Leaf Rust',
            'scientific_name' => 'Hemileia vastatrix',
            'reference_id' => $refId,
        ])->assertCreated()->json('data.disease_id');

        $this->postJson('/api/v1/admin/treatments', [
            'treatment_name' => 'Copper Fungicide Application',
            'treatment_type' => 'chemical',
            'reference_id' => $refId,
            'disease_ids' => [$diseaseId],
        ])->assertCreated();

        // Public catalog exposes disease with treatments
        $this->getJson("/api/v1/diseases/{$diseaseId}")
            ->assertOk()
            ->assertJsonCount(1, 'data.treatments');

        // Farmer submits AI diagnosis with offline client_event_id dedup
        Sanctum::actingAs($farmer->user);
        $diag = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $diseaseId,
            'confidence_score' => 0.92,
            'predicted_label' => 'Coffee leaf rust',
            'model_version' => 'tflite-v1.2',
            'client_event_id' => 'diag-evt-001',
            'image_url' => 'https://storage.googleapis.com/agritech/leaf1.jpg',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        // Repeat with same client_event_id deduplicates
        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $diseaseId,
            'confidence_score' => 0.92,
            'client_event_id' => 'diag-evt-001',
        ])->assertOk()
            ->assertJsonPath('deduplicated', true);

        $caseId = $diag->json('data.case_id');
        $this->getJson("/api/v1/diagnoses/{$caseId}")->assertOk();
        $this->deleteJson("/api/v1/diagnoses/{$caseId}")->assertOk();
    }
}
