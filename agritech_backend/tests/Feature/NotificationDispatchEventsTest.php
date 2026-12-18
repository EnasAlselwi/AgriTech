<?php

/**
 * الوظيفة الأساسية: اختبارات تكامل لحفظ وإرسال إشعارات FCM عند قراءة الحساسات، طلبات الحجز، وتشخيص الأمراض.
 * المدخلات: بيانات تجريبية للمزارع والمشتري والحساسات والطلبات والتشخيص عبر HTTP/Services.
 * المخرجات: التحقق من إنشاء الإشعارات، احترام مدة التهدئة، جدولة SendFcmNotificationJob، وحماية المسار الأساسي.
 */

namespace Tests\Feature;

use App\Contracts\Firebase\FirebaseMessagingInterface;
use App\Jobs\SendFcmNotificationJob;
use App\Models\Buyer;
use App\Models\Disease;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Notification;
use App\Models\Product;
use App\Models\User;
use App\Models\UserDeviceToken;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;
use Tests\Fakes\FakeFirebaseMessaging;
use Tests\TestCase;

class NotificationDispatchEventsTest extends TestCase
{
    use RefreshDatabase;

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    /**
     * الوظيفة الأساسية: التحقق من إرسال إشعار تنبيه الحساس عند تجاوز القواعد مع احترام مدة التهدئة (cooldown).
     */
    public function test_esp32_sensor_alert_creates_notification_dispatches_fcm_and_respects_cooldown(): void
    {
        Queue::fake();
        Carbon::setTestNow(Carbon::parse('2026-12-18 12:00:00'));

        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);

        Sanctum::actingAs($farmer->user);
        $deviceId = $this->postJson('/api/v1/devices', [
            'device_code' => 'ESP32-NOTIF-01',
        ])->assertCreated()->json('data.device_id');

        $sensorId = $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $deviceId,
            'serial_number' => 'DHT22-NOTIF-01',
            'sensor_type' => 'DHT22',
            'unit_of_measure' => '°C / %',
        ])->assertCreated()->json('data.sensor_id');

        Sanctum::actingAs($admin);
        $plainKey = $this->postJson("/api/v1/admin/devices/{$deviceId}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'تنبيه إجهاد حراري',
            'metric_type' => 'temperature',
            'min_threshold' => 34.0,
            'max_threshold' => 60.0,
        ])->assertCreated();

        // 1. القراءة الأولى تتجاوز الحد فتُنشئ إشعاراً وتجدول إرسال FCM
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-NOTIF-01',
                'client_event_id' => 'evt-notif-1',
                'temperature_c' => 36.5,
                'air_humidity_percent' => 45.0,
                'reading_timestamp' => '2026-12-18T12:00:00Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 1);

        $this->assertDatabaseCount('notifications', 1);
        $this->assertDatabaseHas('notifications', [
            'user_id' => $farmer->user_id,
            'notification_type' => 'sensor_alert',
            'reference_id' => $sensorId,
        ]);
        Queue::assertPushed(SendFcmNotificationJob::class, 1);

        // 2. القراءة الثانية خلال مدة التهدئة تحفظ القراءة والتوصية دون تكرار الإشعار
        Carbon::setTestNow(Carbon::parse('2026-12-18 12:05:00'));

        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-NOTIF-01',
                'client_event_id' => 'evt-notif-2',
                'temperature_c' => 37.2,
                'air_humidity_percent' => 43.0,
                'reading_timestamp' => '2026-12-18T12:05:00Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 1);

        $this->assertDatabaseCount('notifications', 1);
        Queue::assertPushed(SendFcmNotificationJob::class, 1);

        // 3. بعد انتهاء مدة التهدئة (30 دقيقة) يتم إرسال إشعار جديد
        Carbon::setTestNow(Carbon::parse('2026-12-18 12:31:00'));

        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'DHT22-NOTIF-01',
                'client_event_id' => 'evt-notif-3',
                'temperature_c' => 38.0,
                'air_humidity_percent' => 40.0,
                'reading_timestamp' => '2026-12-18T12:31:00Z',
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 1);

        $this->assertDatabaseCount('notifications', 2);
        Queue::assertPushed(SendFcmNotificationJob::class, 2);
    }

    /**
     * الوظيفة الأساسية: التحقق من جدولة إشعارات FCM لطلب الحجز الجديد وحماية الطلب عند غياب إعدادات Firebase.
     */
    public function test_reservation_order_dispatches_fcm_and_succeeds_even_when_firebase_unconfigured(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $buyer = Buyer::factory()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $product = Product::factory()->approved($admin)->inCurrency('USD', 1500)->create([
            'farm_id' => $farm->farm_id,
            'available_quantity' => 5000,
        ]);

        UserDeviceToken::query()->create([
            'user_id' => $farmer->user_id,
            'fcm_token' => 'farmer-device-token-001',
            'platform' => 'android',
            'is_active' => true,
        ]);

        // محاكاة غياب credentials في البيئة المحلية للتأكد من عدم تعطل إنشاء الطلب
        config([
            'firebase.project_id' => 'agritech-yemen',
            'firebase.credentials_path' => null,
        ]);

        app(CartService::class)->addItem($buyer, $product, 2000);

        Sanctum::actingAs($buyer->user);
        $response = $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addDay()->toISOString(),
            'description' => 'طلب حجز تجريبي',
        ])->assertCreated();

        $orderId = $response->json('data.reservation_order_id');
        $this->assertSame(
            2,
            Notification::query()->where('reservation_order_id', $orderId)->count(),
        );
    }

    /**
     * الوظيفة الأساسية: التحقق من حفظ وإرسال إشعار تشخيص المرض ومنع التكرار عند إعادة إرسال نفس client_event_id.
     */
    public function test_diagnosis_store_creates_disease_alert_and_dispatches_fcm_safely(): void
    {
        $fakeFcm = new FakeFirebaseMessaging;
        $this->app->instance(FirebaseMessagingInterface::class, $fakeFcm);

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $disease = Disease::query()->create([
            'name_ar' => 'صدأ أوراق البن',
            'name_en' => 'Coffee Leaf Rust',
            'description' => 'مرض فطري',
        ]);

        UserDeviceToken::query()->create([
            'user_id' => $farmer->user_id,
            'fcm_token' => 'farmer-diag-token-001',
            'platform' => 'android',
            'is_active' => true,
        ]);

        Sanctum::actingAs($farmer->user);
        $caseId = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.94,
            'predicted_label' => 'coffee_leaf_rust',
            'client_event_id' => 'diag-notif-evt-01',
        ])->assertCreated()
            ->json('data.case_id');

        $this->assertDatabaseCount('notifications', 1);
        $this->assertDatabaseHas('notifications', [
            'user_id' => $farmer->user_id,
            'notification_type' => 'disease_alert',
            'reference_id' => $caseId,
        ]);
        $this->assertCount(1, $fakeFcm->sent);
        $this->assertSame('farmer-diag-token-001', $fakeFcm->sent[0]['token']);

        // إعادة الإرسال بنفس client_event_id لا تنشئ إشعاراً مكرراً
        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.94,
            'predicted_label' => 'coffee_leaf_rust',
            'client_event_id' => 'diag-notif-evt-01',
        ])->assertOk()
            ->assertJsonPath('deduplicated', true);

        $this->assertDatabaseCount('notifications', 1);
        $this->assertCount(1, $fakeFcm->sent);
    }
}
