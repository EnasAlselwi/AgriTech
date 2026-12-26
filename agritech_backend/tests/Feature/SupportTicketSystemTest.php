<?php

namespace Tests\Feature;

use App\Jobs\SendFcmNotificationJob;
use App\Mail\SupportTicketReplyMail;
use App\Models\Notification;
use App\Models\SupportTicket;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use RuntimeException;
use Tests\TestCase;

class SupportTicketSystemTest extends TestCase
{
    use RefreshDatabase;

    public function test_farmer_creates_support_ticket_with_validation_unique_number_and_staff_notification(): void
    {
        Queue::fake();

        $admin = User::factory()->admin()->create(['preferred_language' => 'en', 'notifications_enabled' => true]);
        $farmer = User::factory()->farmer()->create(['preferred_language' => 'ar', 'notifications_enabled' => true]);

        Sanctum::actingAs($farmer);

        // Required field validation
        $this->postJson('/api/v1/support/tickets', [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['issue_type', 'subject', 'issue_details']);

        // Invalid category rejected
        $this->postJson('/api/v1/support/tickets', [
            'category' => 'unknown_cat',
            'subject' => 'Valid Subject',
            'description' => 'Detailed description text',
        ])->assertUnprocessable();

        // Valid ticket 1
        $res1 = $this->postJson('/api/v1/support/tickets', [
            'category' => 'sensor_readings',
            'subject' => 'Soil moisture reading stuck at zero',
            'description' => 'Sensitive private farm details MUST NOT appear in push previews.',
            'preferred_contact' => 'email',
            'client_event_id' => 'sup-create-001',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false)
            ->assertJsonPath('data.category', 'sensor_readings')
            ->assertJsonPath('data.status', 'open')
            ->assertJsonPath('data.preferred_contact', 'email');

        $ticketNumber1 = $res1->json('data.ticket_number');
        $ticketId1 = $res1->json('data.id');
        $this->assertMatchesRegularExpression('/^AT-\d{4}-\d{6}$/', (string) $ticketNumber1);

        // Duplicate submission with same client_event_id returns original without creating a second row
        $this->postJson('/api/v1/support/tickets', [
            'category' => 'sensor_readings',
            'subject' => 'Soil moisture reading stuck at zero',
            'description' => 'Sensitive private farm details MUST NOT appear in push previews.',
            'preferred_contact' => 'email',
            'client_event_id' => 'sup-create-001',
        ])->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.ticket_number', $ticketNumber1);

        // Second ticket gets unique ticket_number
        $res2 = $this->postJson('/api/v1/support/tickets', [
            'category' => 'complaint_suggestion',
            'subject' => 'Suggestion for app alerts',
            'description' => 'Please add quiet hours for alerts.',
            'preferred_contact' => 'phone',
        ])->assertCreated();
        $this->assertNotSame($ticketNumber1, $res2->json('data.ticket_number'));
        $this->assertDatabaseCount('support_tickets', 2);

        // Admin received privacy-safe notification (no description leak!) and FCM job queued
        $adminNotif = Notification::query()
            ->where('user_id', $admin->user_id)
            ->where('reference_id', $ticketId1)
            ->where('notification_type', 'inquiry')
            ->first();

        $this->assertNotNull($adminNotif);
        $this->assertStringContainsString($ticketNumber1, $adminNotif->title);
        $this->assertStringNotContainsString('Sensitive private farm details', $adminNotif->message);
        Queue::assertPushed(SendFcmNotificationJob::class);
    }

    public function test_ownership_enforcement_and_unauthorized_access_blocked(): void
    {
        $admin = User::factory()->admin()->create();
        $farmerA = User::factory()->farmer()->create();
        $farmerB = User::factory()->farmer()->create();

        Sanctum::actingAs($farmerA);
        $ticketId = $this->postJson('/api/v1/support/tickets', [
            'category' => 'account',
            'subject' => 'Cannot update email',
            'description' => 'Private account issue details.',
            'preferred_contact' => 'phone',
        ])->assertCreated()->json('data.id');

        // Farmer B cannot view, reply, or access admin endpoints
        Sanctum::actingAs($farmerB);
        $this->getJson('/api/v1/support/tickets')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/support/tickets/{$ticketId}")->assertForbidden();
        $this->postJson("/api/v1/support/tickets/{$ticketId}/replies", [
            'message' => 'Trying to hijack ticket',
        ])->assertForbidden();
        $this->getJson('/api/v1/admin/support/tickets')->assertForbidden();
        $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/status", [
            'status' => 'resolved',
        ])->assertForbidden();
        $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/assign", [
            'assigned_to' => $admin->user_id,
        ])->assertForbidden();

        // Farmer A cannot change their own ticket status or assign
        Sanctum::actingAs($farmerA);
        $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/status", [
            'status' => 'closed',
        ])->assertForbidden();
    }

    public function test_full_admin_farmer_conversation_status_assignment_notifications_and_email_reporting(): void
    {
        Queue::fake();
        Config::set('mail.default', 'log');

        $admin = User::factory()->admin()->create(['preferred_language' => 'en', 'notifications_enabled' => true]);
        $farmer = User::factory()->farmer()->create([
            'preferred_language' => 'en',
            'notifications_enabled' => true,
            'phone' => '+967771112233',
        ]);

        // Farmer creates email-preferred ticket
        Sanctum::actingAs($farmer);
        $created = $this->postJson('/api/v1/support/tickets', [
            'category' => 'plant_diagnosis',
            'subject' => 'Diagnosis photo unclear',
            'description' => 'Need help interpreting leaf rust result.',
            'preferred_contact' => 'email',
        ])->assertCreated();
        $ticketId = $created->json('data.id');
        $ticketNumber = $created->json('data.ticket_number');

        // Admin lists with filters, search, and all 6 status counts
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/admin/support/tickets?status=open&category=plant_diagnosis&search='.$ticketNumber)
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.user.phone', '+967771112233')
            ->assertJsonPath('data.0.contact_capabilities.email_configured', false)
            ->assertJsonPath('data.0.contact_capabilities.sms_configured', false)
            ->assertJsonPath('data.0.contact_capabilities.whatsapp_configured', false)
            ->assertJsonPath('counts.open', 1)
            ->assertJsonPath('counts.under_review', 0)
            ->assertJsonPath('counts.in_progress', 0)
            ->assertJsonPath('counts.waiting_for_farmer', 0)
            ->assertJsonPath('counts.resolved', 0)
            ->assertJsonPath('counts.closed', 0);

        // Cannot assign ticket to non-admin farmer
        $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/assign", [
            'assigned_to' => $farmer->user_id,
        ])->assertUnprocessable();

        // Assign to active admin
        $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/assign", [
            'assigned_to' => $admin->user_id,
        ])->assertOk()->assertJsonPath('data.assigned_to', $admin->user_id);

        // Admin replies while MAIL_MAILER=log -> MUST report not_configured (never pretend sent!)
        // Client tries to spoof sender_role='farmer' -> server forces 'admin'
        $adminReply = $this->postJson("/api/v1/admin/support/tickets/{$ticketId}/replies", [
            'message' => 'Please share a daylight photo of the lower leaf.',
            'sender_role' => 'farmer',
            'request_more_info' => true,
            'client_event_id' => 'rep-admin-001',
        ])->assertCreated()
            ->assertJsonPath('data.sender_role', 'admin')
            ->assertJsonPath('ticket_status', 'waiting_for_farmer')
            ->assertJsonPath('email_delivery_status', 'not_configured');

        // Duplicate reply retry returns original without creating duplicate
        $this->postJson("/api/v1/admin/support/tickets/{$ticketId}/replies", [
            'message' => 'Please share a daylight photo of the lower leaf.',
            'client_event_id' => 'rep-admin-001',
        ])->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.id', $adminReply->json('data.id'));

        // Farmer received privacy-safe notification requesting info (no reply body leaked!)
        $ownerNotif = Notification::query()
            ->where('user_id', $farmer->user_id)
            ->where('reference_id', $ticketId)
            ->where('notification_type', 'inquiry')
            ->latest('notification_id')
            ->first();
        $this->assertNotNull($ownerNotif);
        $this->assertStringContainsString('Additional Information Requested', $ownerNotif->title);
        $this->assertStringNotContainsString('daylight photo', $ownerNotif->message);

        // Farmer replies -> status automatically moves to in_progress & sees full conversation
        Sanctum::actingAs($farmer);
        $this->postJson("/api/v1/support/tickets/{$ticketId}/replies", [
            'message' => 'Uploaded a clearer photo taken in the morning.',
            'sender_role' => 'admin', // spoof attempt ignored!
        ])->assertCreated()
            ->assertJsonPath('data.sender_role', 'farmer')
            ->assertJsonPath('ticket_status', 'in_progress');

        $this->getJson("/api/v1/support/tickets/{$ticketId}")
            ->assertOk()
            ->assertJsonCount(2, 'data.replies')
            ->assertJsonPath('data.status', 'in_progress');

        // Admin resolves ticket -> sets resolved_at and notifies farmer
        Sanctum::actingAs($admin);
        $resolved = $this->patchJson("/api/v1/admin/support/tickets/{$ticketId}/status", [
            'status' => 'resolved',
        ])->assertOk()->assertJsonPath('data.status', 'resolved');
        $this->assertNotNull($resolved->json('data.resolved_at'));
    }

    public function test_email_delivery_reports_sent_and_failed_honestly_when_smtp_configured(): void
    {
        Queue::fake();
        Config::set('mail.default', 'smtp');
        Config::set('mail.mailers.smtp.host', 'smtp.example.test');
        Config::set('mail.mailers.smtp.port', 587);

        $admin = User::factory()->admin()->create();
        $farmer = User::factory()->farmer()->create(['preferred_language' => 'en']);
        $ticket = SupportTicket::query()->create([
            'ticket_number' => 'AT-2026-009999',
            'user_id' => $farmer->user_id,
            'issue_type' => 'general_inquiry',
            'subject' => 'Email test',
            'issue_details' => 'Testing SMTP reporting.',
            'preferred_contact' => 'email',
            'ticket_status' => 'open',
        ]);

        // Case 1: SMTP succeeds -> 'sent'
        Mail::fake();
        Sanctum::actingAs($admin);
        $this->postJson("/api/v1/admin/support/tickets/{$ticket->ticket_id}/replies", [
            'message' => 'SMTP success test reply.',
        ])->assertCreated()->assertJsonPath('email_delivery_status', 'sent');
        Mail::assertSent(SupportTicketReplyMail::class);

        // Case 2: SMTP throws -> 'failed' (ticket reply STILL succeeds!)
        Mail::shouldReceive('to')->once()->andThrow(new RuntimeException('SMTP connection refused'));
        $this->postJson("/api/v1/admin/support/tickets/{$ticket->ticket_id}/replies", [
            'message' => 'SMTP failure test reply.',
        ])->assertCreated()->assertJsonPath('email_delivery_status', 'failed');
    }

    public function test_attachment_validation_private_storage_and_access_control(): void
    {
        Storage::fake('local');
        Queue::fake();

        $farmerA = User::factory()->farmer()->create();
        $farmerB = User::factory()->farmer()->create();
        $admin = User::factory()->admin()->create();

        Sanctum::actingAs($farmerA);
        $ticketId = $this->postJson('/api/v1/support/tickets', [
            'category' => 'product',
            'subject' => 'Image upload issue',
            'description' => 'Attaching screenshot.',
        ])->assertCreated()->json('data.id');

        // Reject unsupported executable/php type
        $this->postJson("/api/v1/support/tickets/{$ticketId}/attachments", [
            'file' => UploadedFile::fake()->create('script.php', 10, 'application/x-php'),
        ])->assertUnprocessable();

        // Accept valid PNG under 5MB
        $attId = $this->postJson("/api/v1/support/tickets/{$ticketId}/attachments", [
            'file' => UploadedFile::fake()->image('issue.png', 200, 200),
        ])->assertCreated()->json('data.id');

        // Farmer B blocked from downloading
        Sanctum::actingAs($farmerB);
        $this->get("/api/v1/support/tickets/{$ticketId}/attachments/{$attId}")->assertForbidden();

        // Admin & Farmer A allowed
        Sanctum::actingAs($admin);
        $this->get("/api/v1/support/tickets/{$ticketId}/attachments/{$attId}")->assertOk();
    }
}
