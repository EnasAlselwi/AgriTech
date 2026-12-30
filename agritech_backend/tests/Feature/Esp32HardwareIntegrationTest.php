<?php

namespace Tests\Feature;

use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\User;
use Database\Seeders\SensorTypeSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class Esp32HardwareIntegrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_farmer_can_register_board_provision_key_attach_dht22_and_soil_sensors_and_ingest_readings(): void
    {
        $this->seed(SensorTypeSeeder::class);
        $this->seed(SensorTypeSeeder::class); // idempotent

        $this->getJson('/api/v1/sensor-types')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $user = User::query()->create([
            'username' => 'esp_farmer',
            'first_name' => 'Ali',
            'last_name' => 'Haraz',
            'email' => 'esp.farmer@example.com',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $farmer = Farmer::query()->create([
            'user_id' => $user->user_id,
            'full_name' => 'Ali Haraz',
        ]);
        $farm = Farm::factory()->create([
            'farmer_id' => $farmer->farmer_id,
            'farm_name' => 'Haraz Coffee Farm',
        ]);
        $field = Field::factory()->create([
            'farm_id' => $farm->farm_id,
            'field_name' => 'North Terrace',
            'crop_type' => 'Coffee',
        ]);

        // Another farmer for isolation check
        $otherUser = User::query()->create([
            'username' => 'other_farmer',
            'first_name' => 'Other',
            'last_name' => 'Farmer',
            'email' => 'other.farmer@example.com',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        Farmer::query()->create([
            'user_id' => $otherUser->user_id,
            'full_name' => 'Other Farmer',
        ]);

        $token = $user->createToken('mobile')->plainTextToken;
        $otherToken = $otherUser->createToken('other')->plainTextToken;

        // 1. Register owned ESP32 board
        $devRes = $this->withToken($token)
            ->postJson('/api/v1/devices', [
                'device_code' => 'ESP32-HARAZ-01',
                'device_name' => 'Main Terrace Node',
                'firmware_version' => '1.0.0',
            ])
            ->assertCreated()
            ->assertJsonPath('data.effective_connection_state', 'not_connected');

        $deviceId = (int) $devRes->json('data.device_id');

        // 2. Other farmer cannot provision key for this board
        $this->app['auth']->forgetGuards();
        $this->withToken($otherToken)
            ->postJson("/api/v1/devices/{$deviceId}/provision-key")
            ->assertForbidden();

        // Reset Sanctum cached user before switching back to owner token
        $this->app['auth']->forgetGuards();

        // 3. Owner farmer provisions X-Device-Key for BLE setup
        $keyRes = $this->withToken($token)
            ->postJson("/api/v1/devices/{$deviceId}/provision-key")
            ->assertCreated();

        $deviceKey = (string) $keyRes->json('data.plain_key');
        $this->assertStringStartsWith('esp32_', $deviceKey);

        // 4. Attach DHT22 (GPIO 21) and YL-69 (GPIO 34) sensors
        $dhtRes = $this->withToken($token)
            ->postJson("/api/v1/fields/{$field->field_id}/sensors", [
                'device_id' => $deviceId,
                'serial_number' => 'DHT22-001',
                'sensor_type' => 'DHT22',
                'unit_of_measure' => '°C / %',
                'status' => 'active',
            ])
            ->assertCreated();

        $soilRes = $this->withToken($token)
            ->postJson("/api/v1/fields/{$field->field_id}/sensors", [
                'device_id' => $deviceId,
                'serial_number' => 'YL69-001',
                'sensor_type' => 'YL-69',
                'unit_of_measure' => 'ADC (0-4095)',
                'status' => 'active',
            ])
            ->assertCreated();

        $dhtId = (int) $dhtRes->json('data.sensor_id');
        $soilId = (int) $soilRes->json('data.sensor_id');

        // 5. Board sends heartbeat -> connected
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/heartbeat')
            ->assertOk();

        $this->withToken($token)
            ->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.effective_connection_state', 'connected')
            ->assertJsonPath('data.has_active_key', true);

        // 6. DHT22 valid reading + idempotent retry + 409 payload conflict + 2s guard
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-001',
                'client_event_id' => 'evt-dht-1',
                'temperature_c' => 24.5,
                'air_humidity_percent' => 58.2,
                'reading_timestamp' => '2026-12-19 10:00:00',
            ])
            ->assertCreated()
            ->assertJsonPath('deduplicated', false);

        // Identical retry deduplicates
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-001',
                'client_event_id' => 'evt-dht-1',
                'temperature_c' => 24.5,
                'air_humidity_percent' => 58.2,
                'reading_timestamp' => '2026-12-19 10:00:00',
            ])
            ->assertOk()
            ->assertJsonPath('deduplicated', true);

        // Different payload with same client_event_id -> 409 Conflict
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-001',
                'client_event_id' => 'evt-dht-1',
                'temperature_c' => 30.0,
                'air_humidity_percent' => 40.0,
                'reading_timestamp' => '2026-12-19 10:00:00',
            ])
            ->assertStatus(409);

        // Too close (<2s) for DHT22 -> 422
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-001',
                'client_event_id' => 'evt-dht-2',
                'temperature_c' => 24.7,
                'air_humidity_percent' => 58.0,
                'reading_timestamp' => '2026-12-19 10:00:01',
            ])
            ->assertStatus(422);

        // 7. YL-69 rejects calibrated percentage in soil_humidity, accepts raw ADC 0-4095
        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'YL69-001',
                'client_event_id' => 'evt-soil-bad',
                'soil_moisture_raw_adc' => 2100,
                'soil_humidity' => 50,
            ])
            ->assertStatus(422);

        $this->withHeader('X-Device-Key', $deviceKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'YL69-001',
                'client_event_id' => 'evt-soil-1',
                'soil_moisture_raw_adc' => 2350,
                'reading_timestamp' => '2026-12-19 10:00:03',
            ])
            ->assertCreated();

        // 8. Latest sensor & field endpoints return live DB rows
        $this->withToken($token)
            ->getJson("/api/v1/sensors/{$dhtId}/readings/latest")
            ->assertOk()
            ->assertJsonPath('data.latest_reading.temperature', 24.5);

        $this->withToken($token)
            ->getJson("/api/v1/sensors/{$soilId}/readings/latest")
            ->assertOk()
            ->assertJsonPath('data.latest_reading.soil_moisture_raw_adc', 2350);

        $this->withToken($token)
            ->getJson("/api/v1/fields/{$field->field_id}/readings/latest")
            ->assertOk()
            ->assertJsonCount(2, 'data');

        // 9. Summary returns raw ADC average for YL-69 chart, and CSV export includes both sensors
        $this->withToken($token)
            ->getJson("/api/v1/sensors/{$soilId}/readings/summary?range=24h")
            ->assertOk()
            ->assertJsonPath('data.stats.soil_moisture_raw_adc_avg', 2350);

        $csvRes = $this->withToken($token)
            ->get('/api/v1/sensors/readings/export')
            ->assertOk();
        $csvBody = $csvRes->streamedContent();
        $this->assertStringContainsString('DHT22-001', $csvBody);
        $this->assertStringContainsString('YL69-001', $csvBody);
        $this->assertStringContainsString('2350', $csvBody);

        // 10. Auto-generated device_code & sensor serial_number + GET /api/v1/device/config
        $autoDev = $this->withToken($token)
            ->postJson('/api/v1/devices', ['device_name' => 'Auto Board'])
            ->assertCreated();
        $autoDevId = (int) $autoDev->json('data.device_id');
        $this->assertStringStartsWith('ESP32-', (string) $autoDev->json('data.device_code'));

        $autoKey = (string) $this->withToken($token)
            ->postJson("/api/v1/devices/{$autoDevId}/provision-key")
            ->assertCreated()
            ->json('data.plain_key');

        $autoSensor = $this->withToken($token)
            ->postJson("/api/v1/fields/{$field->field_id}/sensors", [
                'device_id' => $autoDevId,
                'sensor_type' => 'DHT22',
                'unit_of_measure' => '°C / %',
            ])
            ->assertCreated();
        $autoSerial = (string) $autoSensor->json('data.serial_number');
        $this->assertNotEmpty($autoSerial);

        $this->withHeader('X-Device-Key', $autoKey)
            ->getJson('/api/v1/device/config')
            ->assertOk()
            ->assertJsonPath('data.sensors.0.serial_number', $autoSerial);

        // 11. Uncalibrated raw ADC never triggers recommendations
        $this->assertSame(0, AgriculturalRule::query()->count());
        $this->assertDatabaseHas('esp32_devices', [
            'device_id' => $deviceId,
            'connection_state' => 'connected',
        ]);
    }

    public function test_owner_key_provisioning_preserves_previous_key_until_new_key_authenticates_and_reports_status_fields(): void
    {
        $this->seed(SensorTypeSeeder::class);

        $user = User::query()->create([
            'username' => 'rot_farmer',
            'first_name' => 'Saleh',
            'last_name' => 'Haraz',
            'email' => 'rot.farmer@example.com',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $farmer = Farmer::query()->create([
            'user_id' => $user->user_id,
            'full_name' => 'Saleh Haraz',
        ]);
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $token = $user->createToken('mobile')->plainTextToken;

        $deviceId = (int) $this->withToken($token)
            ->postJson('/api/v1/devices', ['device_code' => 'ESP32-SAFE-ROT'])
            ->assertCreated()
            ->json('data.device_id');

        $this->withToken($token)
            ->postJson("/api/v1/fields/{$field->field_id}/sensors", [
                'device_id' => $deviceId,
                'serial_number' => 'YL69-RAIL-1',
                'sensor_type' => 'YL-69',
                'unit_of_measure' => 'ADC (0-4095)',
                'status' => 'active',
            ])
            ->assertCreated();

        // Issue key 1 and authenticate it so board is connected with a confirmed key.
        $key1 = (string) $this->withToken($token)
            ->postJson("/api/v1/devices/{$deviceId}/provision-key")
            ->assertCreated()
            ->assertJsonPath('data.rotation_pending', false)
            ->json('data.plain_key');

        // Active key alone does NOT mean connected yet.
        $this->withToken($token)
            ->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.effective_connection_state', 'not_connected')
            ->assertJsonPath('data.has_active_key', true)
            ->assertJsonPath('data.has_confirmed_key', false)
            ->assertJsonPath('data.has_pending_key', true)
            ->assertJsonPath('data.readings_count', 0);

        $this->withHeader('X-Device-Key', $key1)
            ->postJson('/api/v1/device/heartbeat')
            ->assertOk();

        // Provision key 2 with default settings (deferred rotation: key 1 MUST stay valid!).
        $key2Res = $this->withToken($token)
            ->postJson("/api/v1/devices/{$deviceId}/provision-key")
            ->assertCreated()
            ->assertJsonPath('data.rotation_pending', true)
            ->assertJsonPath('data.revoked_previous_count', 0);
        $key2 = (string) $key2Res->json('data.plain_key');

        // Key 1 MUST still work if BLE provisioning failed / key 2 hasn't checked in yet.
        $this->withHeader('X-Device-Key', $key1)
            ->postJson('/api/v1/device/heartbeat')
            ->assertOk();

        $this->withToken($token)
            ->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.has_confirmed_key', true)
            ->assertJsonPath('data.has_pending_key', true);

        // Once the board authenticates with key 2, key 1 is atomically revoked.
        $this->withHeader('X-Device-Key', $key2)
            ->getJson('/api/v1/device/config')
            ->assertOk()
            ->assertJsonPath('data.sensors.0.serial_number', 'YL69-RAIL-1');

        $this->withHeader('X-Device-Key', $key1)
            ->postJson('/api/v1/device/heartbeat')
            ->assertForbidden();

        // Raw ADC 4095 (dry air / rail max) is stored as raw integer without fabricating percentage.
        $this->withHeader('X-Device-Key', $key2)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'YL69-RAIL-1',
                'client_event_id' => 'evt-rail-4095',
                'soil_moisture_raw_adc' => 4095,
            ])
            ->assertCreated()
            ->assertJsonPath('data.soil_moisture_raw_adc', 4095)
            ->assertJsonPath('data.soil_humidity', null);

        $this->withToken($token)
            ->getJson("/api/v1/devices/{$deviceId}/status")
            ->assertOk()
            ->assertJsonPath('data.has_confirmed_key', true)
            ->assertJsonPath('data.has_pending_key', false)
            ->assertJsonPath('data.readings_count', 1)
            ->assertJsonPath('data.connected_sensor_count', 1);
    }
}
