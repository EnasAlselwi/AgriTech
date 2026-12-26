<?php

namespace Tests\Feature;

use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ApiSharedEndpointsTest extends TestCase
{
    use RefreshDatabase;

    public function test_support_tickets_notifications_fcm_tokens_and_admin_settings_endpoints(): void
    {
        $admin = User::factory()->admin()->create();
        $buyer = User::factory()->buyer()->create();
        $farmer = User::factory()->farmer()->create();

        // Buyer submits AgriMarket reservation support ticket
        Sanctum::actingAs($buyer);
        $ticketId = $this->postJson('/api/v1/support-tickets', [
            'issue_type' => 'reservation_order',
            'issue_details' => 'Need clarification on pickup time.',
        ])->assertCreated()
            ->assertJsonPath('data.ticket_status', 'open')
            ->json('data.ticket_id');

        // Farmer cannot view buyer's ticket
        Sanctum::actingAs($farmer);
        $this->getJson("/api/v1/support-tickets/{$ticketId}")->assertForbidden();

        // Admin updates ticket status (rejects 'cancelled', accepts 'resolved')
        Sanctum::actingAs($admin);
        $this->patchJson("/api/v1/admin/support-tickets/{$ticketId}/status", [
            'ticket_status' => 'cancelled',
        ])->assertUnprocessable();

        $this->patchJson("/api/v1/admin/support-tickets/{$ticketId}/status", [
            'ticket_status' => 'resolved',
        ])->assertOk()
            ->assertJsonPath('data.ticket_status', 'resolved');

        // Notifications ownership & mark read
        $notif = Notification::query()->create([
            'user_id' => $buyer->user_id,
            'title' => 'Order Update',
            'message' => 'Your reservation was updated.',
            'notification_type' => 'reservation_order',
            'read_status' => 'unread',
            'notification_timestamp' => now(),
        ]);

        Sanctum::actingAs($farmer);
        $this->patchJson("/api/v1/notifications/{$notif->notification_id}/read")->assertForbidden();

        Sanctum::actingAs($buyer);
        // 1 ticket status-change notification ('inquiry') + 1 manual reservation notification = 2 total
        $this->getJson('/api/v1/notifications')->assertOk()->assertJsonPath('meta.total', 2);
        $this->patchJson("/api/v1/notifications/{$notif->notification_id}/read")
            ->assertOk()
            ->assertJsonPath('data.read_status', 'read');

        // FCM multi-device registration (android, ios, web), reassignment on shared device, & deactivation on logout
        $this->postJson('/api/v1/device-tokens', [
            'fcm_token' => 'tok-shared-001',
            'platform' => 'web',
            'device_name' => 'Chrome Desktop',
        ])->assertOk()
            ->assertJsonPath('data.user_id', $buyer->user_id)
            ->assertJsonPath('data.is_active', true);

        $this->deleteJson('/api/v1/device-tokens', [
            'fcm_token' => 'tok-shared-001',
        ])->assertOk()
            ->assertJsonPath('deactivated', true);

        $this->assertDatabaseHas('user_device_tokens', [
            'fcm_token' => 'tok-shared-001',
            'is_active' => 0,
        ]);

        // Shared device reassigns cleanly to farmer on login
        Sanctum::actingAs($farmer);
        $this->postJson('/api/v1/device-tokens', [
            'fcm_token' => 'tok-shared-001',
            'platform' => 'ios',
        ])->assertOk()
            ->assertJsonPath('data.user_id', $farmer->user_id)
            ->assertJsonPath('data.platform', 'ios')
            ->assertJsonPath('data.is_active', true);

        // Admin settings endpoint updates settings and validates exchange rate
        Sanctum::actingAs($farmer);
        $this->getJson('/api/v1/admin/settings')->assertForbidden();

        Sanctum::actingAs($admin);
        $this->putJson('/api/v1/admin/settings', [
            'settings' => [
                [
                    'setting_key' => 'usd_to_yer_exchange_rate',
                    'setting_value' => '0',
                ],
            ],
        ])->assertUnprocessable();

        $this->putJson('/api/v1/admin/settings', [
            'settings' => [
                [
                    'setting_key' => 'usd_to_yer_exchange_rate',
                    'setting_value' => '5400000',
                ],
                [
                    'setting_key' => 'app_maintenance_message',
                    'setting_value' => 'All systems operational',
                    'value_type' => 'string',
                    'is_public' => true,
                ],
            ],
        ])->assertOk();

        $this->getJson('/api/v1/admin/settings')
            ->assertOk()
            ->assertJsonCount(2, 'data');
    }
}
