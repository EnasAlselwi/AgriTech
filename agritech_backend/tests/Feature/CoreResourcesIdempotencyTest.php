<?php

namespace Tests\Feature;

use App\Jobs\SendFcmNotificationJob;
use App\Models\Disease;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Notification;
use App\Models\Product;
use App\Models\Setting;
use App\Models\SupportTicket;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CoreResourcesIdempotencyTest extends TestCase
{
    use RefreshDatabase;

    public function test_farm_create_idempotency_conflict_cross_user_and_legacy_fallback(): void
    {
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();

        $payload = [
            'farm_name' => 'مزرعة حراز',
            'governorate' => 'صنعاء',
            'district' => 'مناخة',
            'address' => 'وادي حراز',
            'client_event_id' => 'farm-evt-001',
        ];

        Sanctum::actingAs($farmerA->user);
        $first = $this->postJson('/api/v1/farms', $payload)
            ->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->postJson('/api/v1/farms', $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.farm_id', $first->json('data.farm_id'));

        $this->assertDatabaseCount('farms', 1);

        // Same client_event_id with different payload -> 409
        $this->postJson('/api/v1/farms', [
            ...$payload,
            'farm_name' => 'اسم مختلف',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // Different user reusing same client_event_id -> 409 without leaking data
        Sanctum::actingAs($farmerB->user);
        $this->postJson('/api/v1/farms', $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.farm_id');

        // Legacy client without client_event_id
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'مزرعة بدون معرّف',
            'governorate' => 'إب',
            'district' => 'بعدان',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, Farm::query()->count());
    }

    public function test_field_create_idempotency_conflict_cross_user_and_legacy_fallback(): void
    {
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);

        $payload = [
            'field_name' => 'حقل البن الشمالي',
            'area_value' => 2.5,
            'area_unit' => 'hectare',
            'crop_type' => 'Coffee',
            'notes' => 'قرب الخزان',
            'client_event_id' => 'field-evt-001',
        ];

        Sanctum::actingAs($farmerA->user);
        $first = $this->postJson("/api/v1/farms/{$farmA->farm_id}/fields", $payload)
            ->assertCreated()
            ->assertJsonPath('deduplicated', false);

        // Identical retry does not hit 422 unique field_name rule; returns 200 deduplicated
        $this->postJson("/api/v1/farms/{$farmA->farm_id}/fields", $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.field_id', $first->json('data.field_id'));

        $this->assertDatabaseCount('fields', 1);

        // Conflicting payload -> 409
        $this->postJson("/api/v1/farms/{$farmA->farm_id}/fields", [
            ...$payload,
            'notes' => 'ملاحظة مغايرة',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // Cross-user reuse -> 409 without leaking data
        Sanctum::actingAs($farmerB->user);
        $this->postJson("/api/v1/farms/{$farmB->farm_id}/fields", $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.field_id');

        // Legacy client without client_event_id
        $this->postJson("/api/v1/farms/{$farmB->farm_id}/fields", [
            'field_name' => 'حقل عادي',
            'crop_type' => 'Coffee',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, Field::query()->count());
    }

    public function test_product_create_idempotency_conflict_cross_user_and_legacy_fallback(): void
    {
        Setting::query()->create([
            'setting_key' => Setting::KEY_USD_TO_YER_RATE,
            'setting_value' => '5350000',
        ]);

        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);

        $payload = [
            'farm_id' => $farmA->farm_id,
            'product_name' => 'بن حرازي فاخر',
            'description' => 'محصول الموسم',
            'price' => 4500,
            'currency' => 'USD',
            'available_quantity' => 5000,
            'unit_of_measure' => 'kg',
            'client_event_id' => 'product-evt-001',
        ];

        Sanctum::actingAs($farmerA->user);
        $first = $this->postJson('/api/v1/products', $payload)
            ->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->postJson('/api/v1/products', $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.product_id', $first->json('data.product_id'));

        $this->assertDatabaseCount('products', 1);

        $this->postJson('/api/v1/products', [
            ...$payload,
            'price' => 9900,
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        Sanctum::actingAs($farmerB->user);
        $this->postJson('/api/v1/products', [
            ...$payload,
            'farm_id' => $farmB->farm_id,
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.product_id');

        $this->postJson('/api/v1/products', [
            'farm_id' => $farmB->farm_id,
            'product_name' => 'بن مطري عادي',
            'price' => 3000,
            'currency' => 'USD',
            'available_quantity' => 2000,
            'unit_of_measure' => 'kg',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, Product::query()->count());
    }

    public function test_support_ticket_create_idempotency_conflict_cross_user_and_legacy_fallback(): void
    {
        $userA = User::factory()->create();
        $userB = User::factory()->create();

        $payload = [
            'issue_type' => 'sensor',
            'issue_details' => 'الحساس لا يرسل قراءات منذ الصباح',
            'client_event_id' => 'ticket-evt-001',
        ];

        Sanctum::actingAs($userA);
        $first = $this->postJson('/api/v1/support-tickets', $payload)
            ->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->postJson('/api/v1/support-tickets', $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.ticket_id', $first->json('data.ticket_id'));

        $this->assertDatabaseCount('support_tickets', 1);

        $this->postJson('/api/v1/support-tickets', [
            ...$payload,
            'issue_details' => 'تفاصيل مختلفة',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        Sanctum::actingAs($userB);
        $this->postJson('/api/v1/support-tickets', $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.ticket_id');

        $this->postJson('/api/v1/support-tickets', [
            'issue_type' => 'technical',
            'issue_details' => 'تذكرة بدون client_event_id',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, SupportTicket::query()->count());
    }

    public function test_diagnosis_store_persists_notification_and_queues_fcm_job(): void
    {
        Queue::fake();

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $disease = Disease::query()->create([
            'name_ar' => 'صدأ أوراق البن',
            'name_en' => 'Coffee Leaf Rust',
            'description' => 'Fungal coffee leaf disease',
        ]);

        Sanctum::actingAs($farmer->user);
        $response = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.91,
            'predicted_label' => 'rust',
            'client_event_id' => 'diag-notif-001',
        ])->assertCreated();

        $caseId = $response->json('data.case_id');

        $this->assertDatabaseHas('notifications', [
            'user_id' => $farmer->user_id,
            'notification_type' => 'disease_alert',
            'reference_id' => $caseId,
            'read_status' => 'unread',
        ]);

        Queue::assertPushed(SendFcmNotificationJob::class, 1);

        // Deduplicated retry should not create a second notification
        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.91,
            'predicted_label' => 'rust',
            'client_event_id' => 'diag-notif-001',
        ])->assertOk()->assertJsonPath('deduplicated', true);

        $this->assertSame(
            1,
            Notification::query()
                ->where('user_id', $farmer->user_id)
                ->where('notification_type', 'disease_alert')
                ->where('reference_id', $caseId)
                ->count()
        );
    }
}
