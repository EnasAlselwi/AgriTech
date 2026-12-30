<?php

namespace Tests\Feature;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Notification;
use App\Models\Sensor;
use App\Models\User;
use App\Services\SensorReadingService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Phase1bIotAndNotificationsTest extends TestCase
{
    use RefreshDatabase;

    public function test_sensor_summary_recommendation_completion_and_notifications_work_end_to_end(): void
    {
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create([
            'device_code' => 'ESP32-P1B-01',
            'device_name' => 'Phase 1B Board',
            'status' => 'active',
        ]);
        $sensor = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'SNS-P1B-1',
            'sensor_type' => 'soil',
            'unit_of_measure' => '%',
            'status' => 'active',
        ]);

        AgriculturalRule::query()->create([
            'rule_name' => 'Soil Moisture Optimal',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 30,
            'max_threshold' => 70,
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
        ]);

        /** @var SensorReadingService $service */
        $service = app(SensorReadingService::class);
        $service->ingestForSensor($sensor, [
            'client_event_id' => 'p1b-1',
            'soil_humidity' => 24.0,
            'reading_timestamp' => now()->subHours(2)->toDateTimeString(),
        ]);
        $service->ingestForSensor($sensor, [
            'client_event_id' => 'p1b-2',
            'soil_humidity' => 45.0,
            'reading_timestamp' => now()->subHour()->toDateTimeString(),
        ]);

        // Notification was created automatically for farm owner
        $this->assertDatabaseHas('notifications', [
            'user_id' => $farmer->user_id,
            'notification_type' => 'sensor_alert',
            'read_status' => 'unread',
        ]);

        Sanctum::actingAs($farmer->user);

        // 1. Summary endpoint returns bucketed points for 24h/7d/30d
        $this->getJson("/api/v1/sensors/{$sensor->sensor_id}/readings/summary?range=24h")
            ->assertOk()
            ->assertJsonPath('data.range', '24h')
            ->assertJsonPath('data.stats.count', 2);

        // 2. Farmer devices list returns board
        $this->getJson('/api/v1/devices')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        // 3. Complete recommendation persists
        $rec = AgriculturalRecommendation::query()->firstOrFail();
        $this->patchJson("/api/v1/recommendations/{$rec->recommendation_id}/complete")
            ->assertOk()
            ->assertJsonPath('data.is_completed', true);

        // 4. Unread count + mark-all-read
        $this->getJson('/api/v1/notifications/unread-count')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 1);

        $this->patchJson('/api/v1/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.updated_count', 1);

        $this->getJson('/api/v1/notifications/unread-count')
            ->assertOk()
            ->assertJsonPath('data.unread_count', 0);
    }

    public function test_esp32_heartbeat_and_batch_authenticate_once(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create([
            'device_code' => 'ESP32-HB-01',
            'device_name' => 'Heartbeat Board',
            'status' => 'active',
        ]);
        Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'SNS-HB-1',
            'sensor_type' => 'temperature',
            'unit_of_measure' => '°C',
            'status' => 'active',
        ]);

        Sanctum::actingAs($admin);
        $plainKey = $this->postJson("/api/v1/admin/devices/{$device->device_id}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/heartbeat')
            ->assertOk()
            ->assertJsonPath('data.device_code', 'ESP32-HB-01');

        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/sensor-readings/batch', [
                'readings' => [
                    ['serial_number' => 'SNS-HB-1', 'client_event_id' => 'b-1', 'temperature' => 23.0],
                    ['serial_number' => 'SNS-HB-1', 'client_event_id' => 'b-2', 'temperature' => 24.0],
                ],
            ])->assertCreated()
            ->assertJsonCount(2, 'data');
    }
}
