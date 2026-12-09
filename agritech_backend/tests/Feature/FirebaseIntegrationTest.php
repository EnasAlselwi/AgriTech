<?php

namespace Tests\Feature;

use App\Contracts\Firebase\FirebaseMessagingInterface;
use App\Contracts\Firebase\FirebaseRealtimeDatabaseInterface;
use App\Contracts\Firebase\FirebaseStorageInterface;
use App\Jobs\SendFcmNotificationJob;
use App\Models\Notification;
use App\Models\User;
use App\Models\UserDeviceToken;
use App\Services\Firebase\FcmNotificationDispatcher;
use App\Services\Firebase\FirebaseNotConfiguredException;
use App\Services\Firebase\HttpFirebaseMessagingService;
use App\Services\Firebase\HttpFirebaseRealtimeDatabaseService;
use App\Services\Firebase\HttpFirebaseStorageService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Fakes\FakeFirebaseMessaging;
use Tests\Fakes\FakeFirebaseRealtimeDatabase;
use Tests\Fakes\FakeFirebaseStorage;
use Tests\TestCase;

class FirebaseIntegrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_real_firebase_adapters_never_fabricate_success_when_credentials_are_absent(): void
    {
        config([
            'firebase.project_id' => null,
            'firebase.credentials_path' => null,
            'firebase.storage_bucket' => null,
            'firebase.database_url' => null,
        ]);

        try {
            app(HttpFirebaseStorageService::class)->deleteObject('products/1/a.jpg');
            $this->fail('Storage adapter must throw FirebaseNotConfiguredException when unconfigured.');
        } catch (FirebaseNotConfiguredException) {
            $this->assertTrue(true);
        }

        try {
            app(HttpFirebaseRealtimeDatabaseService::class)->updateDeviceOnlineStatus(1, true, now()->toISOString());
            $this->fail('RTDB adapter must throw FirebaseNotConfiguredException when unconfigured.');
        } catch (FirebaseNotConfiguredException) {
            $this->assertTrue(true);
        }

        try {
            app(HttpFirebaseMessagingService::class)->sendToToken('tok', 'android', 'Title', 'Body');
            $this->fail('FCM adapter must throw FirebaseNotConfiguredException when unconfigured.');
        } catch (FirebaseNotConfiguredException) {
            $this->assertTrue(true);
        }
    }

    public function test_firebase_storage_rtdb_and_fcm_dispatcher_work_with_safe_test_doubles(): void
    {
        $fakeStorage = new FakeFirebaseStorage;
        $fakeRtdb = new FakeFirebaseRealtimeDatabase;
        $fakeFcm = new FakeFirebaseMessaging;

        $this->app->instance(FirebaseStorageInterface::class, $fakeStorage);
        $this->app->instance(FirebaseRealtimeDatabaseInterface::class, $fakeRtdb);
        $this->app->instance(FirebaseMessagingInterface::class, $fakeFcm);

        // 1. Storage separates public product images from private diagnosis images
        $prodUpload = app(FirebaseStorageInterface::class)->uploadProductImage('/tmp/p.jpg', 10, 'coffee.jpg');
        $diagUpload = app(FirebaseStorageInterface::class)->uploadDiagnosisImage('/tmp/d.jpg', 5, 'leaf.jpg');

        $this->assertSame('public', $prodUpload['visibility']);
        $this->assertSame('products/10/coffee.jpg', $prodUpload['object_path']);
        $this->assertSame('private', $diagUpload['visibility']);
        $this->assertSame('diagnoses/5/leaf.jpg', $diagUpload['object_path']);

        // 2. RTDB stores only latest live state & presence
        app(FirebaseRealtimeDatabaseInterface::class)->syncLatestSensorReading(1, 2, ['temperature' => 29.4]);
        app(FirebaseRealtimeDatabaseInterface::class)->updateDeviceOnlineStatus(1, true, '2026-12-04T22:00:00Z');
        $this->assertSame(29.4, $fakeRtdb->state['devices/1/sensors/2/latest']['temperature']);
        $this->assertTrue($fakeRtdb->state['devices/1/status']['online']);

        // 3. FCM dispatches to active android/web/ios tokens, skips logged-out token, and permanently deletes invalid token
        $user = User::factory()->farmer()->create();

        UserDeviceToken::query()->create(['user_id' => $user->user_id, 'fcm_token' => 'tok-android-ok', 'platform' => 'android', 'is_active' => true]);
        UserDeviceToken::query()->create(['user_id' => $user->user_id, 'fcm_token' => 'tok-web-ok', 'platform' => 'web', 'is_active' => true]);
        UserDeviceToken::query()->create(['user_id' => $user->user_id, 'fcm_token' => 'tok-ios-dead', 'platform' => 'ios', 'is_active' => true]);
        UserDeviceToken::query()->create(['user_id' => $user->user_id, 'fcm_token' => 'tok-logged-out', 'platform' => 'android', 'is_active' => false]);

        $fakeFcm->permanentlyInvalidTokens = ['tok-ios-dead'];

        $notification = Notification::query()->create([
            'user_id' => $user->user_id,
            'title' => 'Soil Alert',
            'message' => 'Soil moisture dropped below threshold.',
            'notification_type' => 'sensor_alert',
            'read_status' => 'unread',
            'notification_timestamp' => now(),
        ]);

        $result = app(FcmNotificationDispatcher::class)->dispatch($notification);

        $this->assertSame(2, $result['sent']);
        $this->assertSame(0, $result['failed']);
        $this->assertSame(1, $result['deleted_invalid']);
        $this->assertCount(2, $fakeFcm->sent);

        // Permanently invalid token removed; logged-out token preserved as inactive; SQLite notification preserved
        $this->assertDatabaseMissing('user_device_tokens', ['fcm_token' => 'tok-ios-dead']);
        $this->assertDatabaseHas('user_device_tokens', ['fcm_token' => 'tok-logged-out', 'is_active' => 0]);
        $this->assertDatabaseHas('notifications', ['notification_id' => $notification->notification_id]);

        // Verify queued job handles missing credentials gracefully without throwing fatal errors
        $this->app->bind(FirebaseMessagingInterface::class, HttpFirebaseMessagingService::class);
        config(['firebase.project_id' => null, 'firebase.credentials_path' => null]);
        (new SendFcmNotificationJob($notification->notification_id))->handle(app(FcmNotificationDispatcher::class));
        $this->assertDatabaseHas('notifications', ['notification_id' => $notification->notification_id]);
    }
}
