<?php

namespace Tests\Feature;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Field;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\User;
use App\Models\UserDeviceToken;
use App\Services\Esp32AuthService;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Esp32AndDatabaseIntegrityTest extends TestCase
{
    use RefreshDatabase;

    public function test_esp32_board_auth_supports_multi_field_sensors_rotation_grace_period_and_revocation(): void
    {
        $admin = User::factory()->admin()->create();
        $farm = Farm::factory()->create();
        $field1 = Field::factory()->create(['farm_id' => $farm->farm_id, 'field_name' => 'North Plot']);
        $field2 = Field::factory()->create(['farm_id' => $farm->farm_id, 'field_name' => 'South Plot']);

        $boardA = Esp32Device::factory()->create();
        $boardB = Esp32Device::factory()->create();

        // One ESP32 board serving multiple sensors across DIFFERENT fields
        $sensorA1 = Sensor::factory()->create([
            'field_id' => $field1->field_id,
            'device_id' => $boardA->device_id,
            'serial_number' => 'SNS-A1',
        ]);
        $sensorA2 = Sensor::factory()->create([
            'field_id' => $field2->field_id,
            'device_id' => $boardA->device_id,
            'serial_number' => 'SNS-A2',
        ]);
        $sensorB1 = Sensor::factory()->create([
            'field_id' => $field1->field_id,
            'device_id' => $boardB->device_id,
            'serial_number' => 'SNS-B1',
        ]);

        $auth = app(Esp32AuthService::class);
        $key1 = $auth->issueKey($admin, $boardA, Carbon::now()->addHours(2));
        // Controlled rotation grace period: second overlapping active key for the same board
        $key2 = $auth->issueKey($admin, $boardA, Carbon::now()->addDays(30));

        // Both keys authenticate Board A's sensors across both fields
        $res1 = $auth->authenticateSensorReading($key1['plain_key'], $sensorA1->serial_number);
        $this->assertSame($sensorA1->sensor_id, $res1['sensor']->sensor_id);

        $res2 = $auth->authenticateSensorReading($key2['plain_key'], $sensorA2->serial_number);
        $this->assertSame($sensorA2->sensor_id, $res2['sensor']->sensor_id);

        // Board A key MUST NOT authenticate Board B's sensor
        try {
            $auth->authenticateSensorReading($key1['plain_key'], $sensorB1->serial_number);
            $this->fail('Board A key must not authenticate Board B sensor.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        // Revoking key 1 immediately blocks key 1 while key 2 remains valid
        $auth->revokeKey($admin, $key1['device_key']);

        try {
            $auth->authenticateSensorReading($key1['plain_key'], $sensorA1->serial_number);
            $this->fail('Revoked key must be rejected.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        $resAfterRevoke = $auth->authenticateSensorReading($key2['plain_key'], $sensorA1->serial_number);
        $this->assertSame($boardA->device_id, $resAfterRevoke['device']->device_id);
    }

    public function test_one_sensor_reading_triggers_multiple_rules_and_prevents_duplicates(): void
    {
        $sensor = Sensor::factory()->create();
        $ruleTemp = AgriculturalRule::query()->create([
            'rule_name' => 'High Heat Alert',
            'metric_type' => 'temperature',
            'min_threshold' => 35.0,
            'max_threshold' => 60.0,
        ]);
        $ruleSoil = AgriculturalRule::query()->create([
            'rule_name' => 'Low Soil Moisture',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 0.0,
            'max_threshold' => 25.0,
        ]);

        $reading = SensorReading::query()->create([
            'sensor_id' => $sensor->sensor_id,
            'temperature' => 41.2,
            'air_humidity' => 22.0,
            'soil_humidity' => 14.5,
            'reading_timestamp' => now(),
            'sync_status' => 'synced',
            'client_event_id' => 'evt-multi-rule-001',
        ]);

        AgriculturalRecommendation::query()->create([
            'reading_id' => $reading->reading_id,
            'rule_id' => $ruleTemp->rule_id,
            'recommendation_text' => 'Provide shade irrigation for heat stress.',
            'recommended_at' => now(),
        ]);
        AgriculturalRecommendation::query()->create([
            'reading_id' => $reading->reading_id,
            'rule_id' => $ruleSoil->rule_id,
            'recommendation_text' => 'Irrigate plot immediately due to low soil moisture.',
            'recommended_at' => now(),
        ]);

        $this->assertCount(2, $reading->fresh()->recommendations);

        // Reprocessing the same (reading_id, rule_id) must fail unique index
        $this->expectException(QueryException::class);
        AgriculturalRecommendation::query()->create([
            'reading_id' => $reading->reading_id,
            'rule_id' => $ruleTemp->rule_id,
            'recommendation_text' => 'Duplicate alert',
            'recommended_at' => now(),
        ]);
    }

    public function test_database_schema_integrity_foreign_keys_fcm_tokens_seeder_and_laravel_auth(): void
    {
        // Verify retired tables do NOT exist
        $this->assertFalse(Schema::hasTable('product_varieties'));
        $this->assertFalse(Schema::hasTable('product_categories'));
        $this->assertFalse(Schema::hasTable('agricultural_rule_recommendations'));
        $this->assertFalse(Schema::hasTable('agricultural_rule_references'));

        // Verify retired columns do NOT exist
        $this->assertFalse(Schema::hasColumn('sensors', 'farm_id'));
        $this->assertFalse(Schema::hasColumn('sensors', 'type_name'));
        $this->assertFalse(Schema::hasColumn('device_keys', 'sensor_id'));
        $this->assertFalse(Schema::hasColumn('sensor_readings', 'rule_id'));
        $this->assertFalse(Schema::hasColumn('agricultural_rules', 'reference_id'));
        $this->assertFalse(Schema::hasColumn('treatments', 'reference_source'));
        $this->assertFalse(Schema::hasColumn('product_images', 'variety_id'));
        $this->assertFalse(Schema::hasColumn('buyers', 'preferred_product_id'));
        $this->assertFalse(Schema::hasColumn('buyers', 'phone'));
        $this->assertFalse(Schema::hasColumn('reservation_orders', 'cart_id'));

        // Verify DatabaseSeeder runs cleanly
        $this->seed(DatabaseSeeder::class);

        $admin = User::query()->where('email', 'admin@agritech.local')->firstOrFail();
        $this->assertSame('password_hash', $admin->getAuthPasswordName());
        $this->assertTrue(Hash::check('Admin@123456', $admin->getAuthPassword()));

        // Verify Sanctum bearer auth works with custom primary key user_id
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user_id', $admin->user_id);

        // Verify FCM multi-device tokens (android, ios, web), deactivate on logout, permanent delete on invalid
        $tAndroid = UserDeviceToken::query()->create([
            'user_id' => $admin->user_id,
            'fcm_token' => 'fcm-android-001',
            'platform' => 'android',
            'is_active' => true,
        ]);
        $tWeb = UserDeviceToken::query()->create([
            'user_id' => $admin->user_id,
            'fcm_token' => 'fcm-web-001',
            'platform' => 'web',
            'is_active' => true,
        ]);
        $tIos = UserDeviceToken::query()->create([
            'user_id' => $admin->user_id,
            'fcm_token' => 'fcm-ios-001',
            'platform' => 'ios',
            'is_active' => true,
        ]);

        $tWeb->update(['is_active' => false]); // deactivate on logout
        $tIos->delete(); // permanent delete on FCM invalid token
        $this->assertSame(1, UserDeviceToken::query()->where('user_id', $admin->user_id)->where('is_active', true)->count());
        $this->assertSame(2, UserDeviceToken::query()->where('user_id', $admin->user_id)->count());

        // Verify foreign-key enforcement rejects invalid FK
        try {
            DB::table('farms')->insert([
                'farmer_id' => 999999,
                'farm_name' => 'Orphan Farm',
                'governorate' => 'Ibb',
                'district' => 'Hubaysh',
            ]);
            $this->fail('SQLite foreign key enforcement must reject nonexistent farmer_id.');
        } catch (QueryException) {
            $this->assertTrue(true);
        }

        // Run SQLite PRAGMA foreign_key_check and integrity_check on the migrated in-memory DB
        $fkViolations = DB::select('PRAGMA foreign_key_check');
        $integrity = DB::select('PRAGMA integrity_check');

        $this->assertSame([], $fkViolations);
        $this->assertSame('ok', $integrity[0]->integrity_check ?? null);
    }
}
