<?php

namespace Tests\Feature;

use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\User;
use Database\Seeders\SensorTypeSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class IoTSensorManagementAndConnectivityTest extends TestCase
{
    use RefreshDatabase;

    public function test_sensor_type_seeder_is_idempotent_and_exposed_via_api(): void
    {
        $this->seed(SensorTypeSeeder::class);
        $this->seed(SensorTypeSeeder::class);

        $this->assertDatabaseCount('sensor_types', 2);

        $res = $this->getJson('/api/v1/sensor-types')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $codes = collect($res->json('data'))->pluck('code')->all();
        $this->assertEqualsCanonicalizing(['DHT22', 'YL-69'], $codes);
    }

    public function test_farmer_owns_esp32_devices_and_multi_sensor_field_assignment_with_strict_isolation(): void
    {
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();

        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $fieldA1 = Field::factory()->create(['farm_id' => $farmA->farm_id, 'field_name' => 'North Terrace']);
        $fieldA2 = Field::factory()->create(['farm_id' => $farmA->farm_id, 'field_name' => 'South Terrace']);

        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);
        $fieldB1 = Field::factory()->create(['farm_id' => $farmB->farm_id, 'field_name' => 'Other Farmer Field']);

        // Farmer A registers an ESP32 board
        Sanctum::actingAs($farmerA->user);
        $deviceRes = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-FARM-A-01',
            'device_name' => 'Terrace Controller 1',
            'firmware_version' => '1.0.0',
        ])->assertCreated()
            ->assertJsonPath('data.farmer_id', $farmerA->farmer_id)
            ->assertJsonPath('data.effective_connection_state', 'not_connected');

        $deviceId = $deviceRes->json('data.device_id');

        // Farmer A attaches BOTH DHT22 and YL-69 sensors to the SAME ESP32 board and field
        $dhtId = $this->postJson("/api/v1/fields/{$fieldA1->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'DHT22-A-001',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => 'C/%',
            'description' => 'Canopy DHT22',
        ])->assertCreated()
            ->assertJsonPath('data.field_id', $fieldA1->field_id)
            ->assertJsonPath('data.device_id', $deviceId)
            ->assertJsonPath('data.effective_connection_state', 'not_connected')
            ->json('data.sensor_id');

        $yl69Id = $this->postJson("/api/v1/fields/{$fieldA1->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'YL69-A-001',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'raw_adc',
            'description' => 'Root Zone YL-69',
        ])->assertCreated()
            ->assertJsonPath('data.field_id', $fieldA1->field_id)
            ->assertJsonPath('data.device_id', $deviceId)
            ->json('data.sensor_id');

        // Farmer A can list all owned sensors and filter by field
        $this->getJson('/api/v1/sensors')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->getJson("/api/v1/fields/{$fieldA1->field_id}/sensors")
            ->assertOk()
            ->assertJsonCount(2, 'data');

        // Farmer A can reassign sensor to another owned field and change status
        $this->patchJson("/api/v1/sensors/{$yl69Id}", [
            'field_id' => $fieldA2->field_id,
            'status' => 'maintenance',
        ])->assertOk()
            ->assertJsonPath('data.field_id', $fieldA2->field_id)
            ->assertJsonPath('data.status', 'maintenance');

        // Farmer A cannot move sensor to Farmer B's field
        $this->patchJson("/api/v1/sensors/{$dhtId}", [
            'field_id' => $fieldB1->field_id,
        ])->assertForbidden();

        // Farmer A can check real device status (not_connected, no active key yet)
        $this->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.effective_connection_state', 'not_connected')
            ->assertJsonPath('data.has_active_key', false)
            ->assertJsonPath('data.sensor_count', 2)
            ->assertJsonPath('data.connected_sensor_count', 0);

        // Farmer B is strictly isolated from Farmer A's devices, sensors, and readings
        Sanctum::actingAs($farmerB->user);
        $this->getJson('/api/v1/devices')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/sensors')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/devices/{$deviceId}")->assertForbidden();
        $this->getJson("/api/v1/devices/{$deviceId}/status")->assertForbidden();
        $this->getJson("/api/v1/sensors/{$dhtId}")->assertForbidden();
        $this->getJson("/api/v1/fields/{$fieldA1->field_id}/readings/latest")->assertForbidden();

        // Farmer B cannot attach a sensor to Farmer A's ESP32 controller
        $this->postJson("/api/v1/fields/{$fieldB1->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'HIJACK-001',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => 'C/%',
        ])->assertForbidden();
    }

    public function test_dht22_and_yl69_strict_validation_raw_adc_dedup_key_rotation_and_history_filters(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);

        Sanctum::actingAs($farmer->user);
        $deviceId = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-VAL-01',
            'device_name' => 'Validation Board',
        ])->assertCreated()->json('data.device_id');

        $otherDeviceId = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-VAL-02',
            'device_name' => 'Second Board',
        ])->assertCreated()->json('data.device_id');

        $dhtId = $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'SNS-DHT22-01',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => 'C/%',
        ])->assertCreated()->json('data.sensor_id');

        $yl69Id = $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'SNS-YL69-01',
            'sensor_type' => 'YL-69',
            'unit_of_measure' => 'raw_adc',
        ])->assertCreated()->json('data.sensor_id');

        // Sensor on a different board to verify board-to-sensor binding
        $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $otherDeviceId,
            'serial_number' => 'SNS-OTHER-BOARD',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => 'C/%',
        ])->assertCreated();

        // Admin issues initial board key
        Sanctum::actingAs($admin);
        $plainKey1 = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        // Unauthenticated / invalid key rejected with 403
        $this->postJson('/api/v1/device/readings', [
            'serial_number' => 'SNS-DHT22-01',
            'client_event_id' => 'evt-no-key',
            'temperature_c' => 24.5,
            'air_humidity_percent' => 55.0,
        ])->assertForbidden();

        $this->withHeader('X-Device-Key', 'invalid-key-value')
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT22-01',
                'client_event_id' => 'evt-bad-key',
                'temperature_c' => 24.5,
                'air_humidity_percent' => 55.0,
            ])->assertForbidden();

        // Wrong-board sensor rejected with 403
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-OTHER-BOARD',
                'client_event_id' => 'evt-wrong-board',
                'temperature_c' => 24.5,
                'air_humidity_percent' => 55.0,
            ])->assertForbidden();

        // DHT22 rejects soil_moisture_raw_adc and out-of-range temperature
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT22-01',
                'client_event_id' => 'evt-dht-bad-soil',
                'soil_moisture_raw_adc' => 1500,
            ])->assertUnprocessable();

        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT22-01',
                'client_event_id' => 'evt-dht-oob',
                'temperature_c' => 95.0,
            ])->assertUnprocessable();

        // YL-69 rejects percentage soil_humidity, temperature, or >4095 raw ADC
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-pct',
                'soil_humidity' => 45.0,
            ])->assertUnprocessable();

        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-oob',
                'soil_moisture_raw_adc' => 5000,
            ])->assertUnprocessable();

        // Valid DHT22 readings at two timestamps
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT22-01',
                'client_event_id' => 'evt-dht-1',
                'temperature_c' => 22.4,
                'air_humidity_percent' => 61.5,
                'reading_timestamp' => '2026-12-10T10:00:00Z',
            ])->assertCreated()
            ->assertJsonPath('deduplicated', false)
            ->assertJsonPath('data.temperature_c', 22.4)
            ->assertJsonPath('data.air_humidity_percent', 61.5);

        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-DHT22-01',
                'client_event_id' => 'evt-dht-2',
                'temperature_c' => 25.8,
                'air_humidity_percent' => 54.0,
                'reading_timestamp' => '2026-12-15T10:00:00Z',
            ])->assertCreated();

        // Valid YL-69 raw ADC reading (stored raw, soil_humidity remains null)
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-1',
                'soil_moisture_raw_adc' => 2740,
                'reading_timestamp' => '2026-12-15T10:05:00Z',
            ])->assertCreated()
            ->assertJsonPath('data.soil_moisture_raw_adc', 2740)
            ->assertJsonPath('data.soil_humidity', null);

        // Duplicate client_event_id deduplicates cleanly
        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-1',
                'soil_moisture_raw_adc' => 2740,
                'reading_timestamp' => '2026-12-15T10:05:00Z',
            ])->assertOk()
            ->assertJsonPath('deduplicated', true);

        // Admin rotates key -> old key immediately blocked, new key works
        Sanctum::actingAs($admin);
        $plainKey2 = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys/rotate")
            ->assertCreated()
            ->json('data.plain_key');

        $this->withHeader('X-Device-Key', $plainKey1)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-old-key',
                'soil_moisture_raw_adc' => 2500,
            ])->assertForbidden();

        $this->withHeader('X-Device-Key', $plainKey2)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-2',
                'soil_moisture_raw_adc' => 2610,
                'reading_timestamp' => '2026-12-15T10:15:00Z',
            ])->assertCreated();

        // Farmer verifies live device status, latest readings, and date-filtered history
        Sanctum::actingAs($farmer->user);

        $this->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.effective_connection_state', 'connected')
            ->assertJsonPath('data.has_active_key', true)
            ->assertJsonPath('data.connected_sensor_count', 2);

        $this->getJson("/api/v1/sensors/{$yl69Id}/readings/latest")
            ->assertOk()
            ->assertJsonPath('data.effective_connection_state', 'connected')
            ->assertJsonPath('data.latest_reading.soil_moisture_raw_adc', 2610);

        $this->getJson("/api/v1/fields/{$field->field_id}/readings/latest")
            ->assertOk()
            ->assertJsonCount(3, 'data'); // 2 sensors on board 1 + 1 sensor on board 2

        // Date-range filtering on DHT22 history returns only the 2026-12-15 reading
        $this->getJson("/api/v1/sensors/{$dhtId}/readings?from=2026-12-14T00:00:00Z&per_page=10")
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.temperature_c', 25.8);

        // Inactive sensor rejects ingestion
        $this->patchJson("/api/v1/sensors/{$yl69Id}", ['status' => 'inactive'])->assertOk();
        $this->withHeader('X-Device-Key', $plainKey2)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-YL69-01',
                'client_event_id' => 'evt-yl-inactive',
                'soil_moisture_raw_adc' => 2400,
            ])->assertForbidden();
    }
}
