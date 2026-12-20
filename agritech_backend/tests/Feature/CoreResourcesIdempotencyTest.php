<?php

namespace Tests\Feature;

use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\Setting;
use App\Models\SupportTicket;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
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

        // نفس المعرّف بحمولة مختلفة -> 409
        $this->postJson('/api/v1/farms', [
            ...$payload,
            'farm_name' => 'اسم مختلف',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // مستخدم آخر يحاول استخدام نفس client_event_id -> 409 دون تسريب
        Sanctum::actingAs($farmerB->user);
        $this->postJson('/api/v1/farms', $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.farm_id');

        // توافق خلفي بدون client_event_id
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

        // إعادة الإرسال بنفس الاسم وclient_event_id لا تتوقف عند 422 unique
        $this->postJson("/api/v1/farms/{$farmA->farm_id}/fields", $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.field_id', $first->json('data.field_id'));

        $this->assertDatabaseCount('fields', 1);

        // نفس المعرّف بحمولة مختلفة -> 409
        $this->postJson("/api/v1/farms/{$farmA->farm_id}/fields", [
            ...$payload,
            'notes' => 'ملاحظة مغايرة',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // مستخدم آخر على مزرعته -> 409 دون تسريب
        Sanctum::actingAs($farmerB->user);
        $this->postJson("/api/v1/farms/{$farmB->farm_id}/fields", $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.field_id');

        // توافق خلفي بدون client_event_id
        $this->postJson("/api/v1/farms/{$farmB->farm_id}/fields", [
            'field_name' => 'حقل عادي',
            'crop_type' => 'Coffee',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, Field::query()->count());
    }

    public function test_product_create_idempotency_conflict_cross_user_and_legacy_fallback(): void
    {
        Setting::query()->updateOrCreate(
            ['setting_key' => Setting::KEY_USD_TO_YER_RATE],
            ['setting_value' => (string) (530 * Setting::EXCHANGE_RATE_SCALE)],
        );

        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);

        $payload = [
            'farm_id' => $farmA->farm_id,
            'product_name' => 'بن حراز فاخر',
            'price' => 2500,
            'currency' => 'USD',
            'available_quantity' => 50000,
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

        // حمولة مختلفة بنفس client_event_id -> 409
        $this->postJson('/api/v1/products', [
            ...$payload,
            'price' => 3000,
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // مستخدم آخر على مزرعته -> 409 دون تسريب
        Sanctum::actingAs($farmerB->user);
        $this->postJson('/api/v1/products', [
            ...$payload,
            'farm_id' => $farmB->farm_id,
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.product_id');

        // توافق خلفي بدون client_event_id
        $this->postJson('/api/v1/products', [
            'farm_id' => $farmB->farm_id,
            'product_name' => 'بن عادي',
            'price' => 1500,
            'currency' => 'USD',
            'available_quantity' => 10000,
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
            'issue_type' => 'technical',
            'issue_details' => 'تأخر المزامنة عند ضعف الشبكة',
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

        // حمولة مختلفة بنفس client_event_id -> 409
        $this->postJson('/api/v1/support-tickets', [
            ...$payload,
            'issue_details' => 'تفاصيل مختلفة',
        ])->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT');

        // مستخدم آخر -> 409 دون تسريب
        Sanctum::actingAs($userB);
        $this->postJson('/api/v1/support-tickets', $payload)
            ->assertStatus(409)
            ->assertJsonPath('error_code', 'IDEMPOTENCY_PAYLOAD_CONFLICT')
            ->assertJsonMissingPath('data.ticket_id');

        // توافق خلفي بدون client_event_id
        $this->postJson('/api/v1/support-tickets', [
            'issue_type' => 'other',
            'issue_details' => 'تذكرة عادية',
        ])->assertCreated()
            ->assertJsonPath('deduplicated', false);

        $this->assertSame(2, SupportTicket::query()->count());
    }
}
