<?php

namespace Tests\Feature;

use App\Jobs\SendFcmNotificationJob;
use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Notification;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\Setting;
use App\Models\User;
use App\Models\UserDeviceToken;
use App\Services\DiagnosisImageService;
use App\Services\Esp32AuthService;
use App\Services\FarmImageService;
use App\Services\Firebase\FirebaseAccessTokenProvider;
use App\Services\Firebase\HttpFirebaseMessagingService;
use App\Services\ProductImageService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SubsystemHardeningTest extends TestCase
{
    use RefreshDatabase;

    private function makeUser(string $role, bool $notifEnabled = true, string $lang = 'ar'): User
    {
        return User::query()->create([
            'username' => $role.'_'.Str::random(6),
            'first_name' => ucfirst($role),
            'last_name' => 'Test',
            'email' => Str::random(6).'@example.test',
            'password_hash' => bcrypt('Secret123!'),
            'phone' => '7'.random_int(10000000, 99999999),
            'role' => $role,
            'account_status' => 'active',
            'notifications_enabled' => $notifEnabled,
            'preferred_language' => $lang,
        ]);
    }

    public function test_new_pending_product_notifies_active_admins_without_duplicate_on_retry(): void
    {
        Queue::fake();
        Setting::query()->create([
            'setting_key' => Setting::KEY_USD_TO_YER_RATE,
            'setting_value' => '5350000',
        ]);
        $adminAr = $this->makeUser('admin', true, 'ar');
        $adminEn = $this->makeUser('admin', true, 'en');
        $adminMuted = $this->makeUser('admin', false, 'ar');
        $farmerUser = $this->makeUser('farmer');
        $farmer = Farmer::query()->create([
            'user_id' => $farmerUser->user_id,
            'full_name' => 'Farmer Test',
            'governorate' => 'Sanaa',
            'district' => 'Bani Matar',
        ]);
        $farm = Farm::query()->create([
            'farmer_id' => $farmer->farmer_id,
            'farm_name' => 'Test Farm',
            'governorate' => 'Sanaa',
            'district' => 'Bani Matar',
        ]);

        Sanctum::actingAs($farmerUser);
        $eventId = (string) Str::uuid();
        $payload = [
            'farm_id' => $farm->farm_id,
            'product_name' => 'Test Coffee',
            'description' => 'Arabica test lot',
            'price' => 150000,
            'currency' => 'YER',
            'available_quantity' => 5,
            'unit_of_measure' => 'kg',
            'client_event_id' => $eventId,
        ];

        $res1 = $this->postJson('/api/v1/products', $payload)->assertCreated();
        $productId = $res1->json('data.product_id');

        $this->assertDatabaseHas('notifications', [
            'user_id' => $adminAr->user_id,
            'notification_type' => 'system',
            'reference_id' => $productId,
            'title' => 'منتج جديد بانتظار المراجعة',
        ]);
        $this->assertDatabaseHas('notifications', [
            'user_id' => $adminEn->user_id,
            'notification_type' => 'system',
            'reference_id' => $productId,
            'title' => 'New Product Awaiting Review',
        ]);
        $this->assertDatabaseMissing('notifications', [
            'user_id' => $adminMuted->user_id,
            'reference_id' => $productId,
        ]);

        // Retry with same client_event_id must not create duplicate notifications.
        $this->postJson('/api/v1/products', $payload)->assertOk()->assertJsonPath('deduplicated', true);
        $this->assertSame(
            2,
            Notification::query()->where('reference_id', $productId)->where('notification_type', 'system')->count()
        );
        Queue::assertPushed(SendFcmNotificationJob::class, 2);
    }

    public function test_logout_and_logout_all_deactivate_device_tokens_safely(): void
    {
        $user = $this->makeUser('farmer');
        $otherUser = $this->makeUser('farmer');

        UserDeviceToken::query()->create([
            'user_id' => $user->user_id,
            'fcm_token' => 'token_device_a_'.Str::random(12),
            'platform' => 'android',
            'is_active' => true,
        ]);
        $tokenB = UserDeviceToken::query()->create([
            'user_id' => $user->user_id,
            'fcm_token' => 'token_device_b_'.Str::random(12),
            'platform' => 'android',
            'is_active' => true,
        ]);
        $otherToken = UserDeviceToken::query()->create([
            'user_id' => $otherUser->user_id,
            'fcm_token' => 'token_other_'.Str::random(12),
            'platform' => 'android',
            'is_active' => true,
        ]);

        $plainToken = $user->createToken('test-a')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer '.$plainToken)
            ->postJson('/api/v1/auth/logout', ['fcm_token' => $tokenB->fcm_token])
            ->assertOk();

        $this->assertFalse((bool) $tokenB->fresh()->is_active);
        $this->assertTrue((bool) $otherToken->fresh()->is_active);

        $plainToken2 = $user->createToken('test-b')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer '.$plainToken2)
            ->postJson('/api/v1/auth/logout-all')
            ->assertOk();

        $this->assertSame(0, UserDeviceToken::query()->where('user_id', $user->user_id)->where('is_active', true)->count());
        $this->assertTrue((bool) $otherToken->fresh()->is_active);
    }

    public function test_fcm_android_payload_sets_notification_channel_id(): void
    {
        config(['firebase.project_id' => 'agritech-test']);
        Http::fake([
            'https://fcm.googleapis.com/*' => Http::response(['name' => 'projects/agritech-test/messages/1'], 200),
        ]);

        $tokenProvider = $this->mock(FirebaseAccessTokenProvider::class);
        $tokenProvider->shouldReceive('getAccessToken')->once()->andReturn('fake-oauth-token');

        $svc = new HttpFirebaseMessagingService($tokenProvider);
        $res = $svc->sendToToken('fcm-tok', 'android', 'Title', 'Body', ['notification_type' => 'inquiry']);

        $this->assertTrue($res['ok']);
        Http::assertSent(function ($request) {
            return data_get($request->data(), 'message.android.notification.channel_id') === 'agritech_notifications';
        });
    }

    public function test_sensor_alert_uses_cooldown_and_sets_sensor_reference_id_and_device_config_exposes_rules(): void
    {
        Queue::fake();
        $admin = $this->makeUser('admin');
        $farmerUser = $this->makeUser('farmer');
        $farmer = Farmer::query()->create([
            'user_id' => $farmerUser->user_id,
            'full_name' => 'Sensor Farmer',
            'governorate' => 'Taiz',
            'district' => 'Sama',
        ]);
        $farm = Farm::query()->create([
            'farmer_id' => $farmer->farmer_id,
            'farm_name' => 'Taiz Farm',
            'governorate' => 'Taiz',
            'district' => 'Sama',
        ]);
        $field = Field::query()->create([
            'farm_id' => $farm->farm_id,
            'field_name' => 'Field 1',
        ]);
        $device = Esp32Device::query()->create([
            'farmer_id' => $farmer->farmer_id,
            'device_code' => 'ESP-TEST-1',
            'device_name' => 'Board 1',
            'status' => 'active',
        ]);
        $sensor = Sensor::query()->create([
            'field_id' => $field->field_id,
            'device_id' => $device->device_id,
            'serial_number' => 'DHT22-SN-001',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
            'status' => 'active',
        ]);
        AgriculturalRule::query()->create([
            'rule_name' => 'High Heat Alert',
            'metric_type' => 'temperature',
            'condition_type' => 'above_max',
            'min_threshold' => 10,
            'max_threshold' => 30,
            'validation_status' => 'approved',
            'is_active' => true,
        ]);

        $issued = app(Esp32AuthService::class)->issueKey($admin, $device);
        $plainKey = $issued['plain_key'];

        $this->withHeader('X-Device-Key', $plainKey)
            ->getJson('/api/v1/device/config')
            ->assertOk()
            ->assertJsonPath('data.sample_interval_seconds', 300)
            ->assertJsonPath('data.upload_interval_seconds', 1800)
            ->assertJsonCount(1, 'data.active_rules');

        // Two readings breaching the same threshold within cooldown -> only 1 alert notification!
        $this->withHeader('X-Device-Key', $plainKey)->postJson('/api/v1/device/readings', [
            'serial_number' => 'DHT22-SN-001',
            'client_event_id' => (string) Str::uuid(),
            'temperature_c' => 38.5,
            'air_humidity_percent' => 45,
            'reading_timestamp' => now()->subMinutes(10)->toIso8601String(),
        ])->assertCreated();

        $this->withHeader('X-Device-Key', $plainKey)->postJson('/api/v1/device/readings', [
            'serial_number' => 'DHT22-SN-001',
            'client_event_id' => (string) Str::uuid(),
            'temperature_c' => 39.0,
            'air_humidity_percent' => 44,
            'reading_timestamp' => now()->subMinutes(5)->toIso8601String(),
        ])->assertCreated();

        $alerts = Notification::query()
            ->where('user_id', $farmerUser->user_id)
            ->where('notification_type', 'sensor_alert')
            ->get();

        $this->assertCount(1, $alerts);
        $this->assertSame($sensor->sensor_id, (int) $alerts->first()->reference_id);
        $this->assertStringContainsString('38.5', (string) $alerts->first()->message);
    }

    public function test_image_services_reject_path_traversal_on_delete(): void
    {
        Storage::fake('public');
        Storage::disk('public')->put('secret.txt', 'keep');

        app(ProductImageService::class)->deleteByUrl('/storage/products/../../secret.txt');
        app(FarmImageService::class)->deleteByUrl('/storage/farms/../secret.txt');
        app(DiagnosisImageService::class)->deleteByUrl('/storage/diagnoses/../secret.txt');

        Storage::disk('public')->assertExists('secret.txt');
    }
}
