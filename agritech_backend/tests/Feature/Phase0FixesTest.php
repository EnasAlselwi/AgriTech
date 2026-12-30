<?php

namespace Tests\Feature;

use App\Models\AgriculturalReference;
use App\Models\AgriculturalRule;
use App\Models\DiseaseCaseLog;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Phase0FixesTest extends TestCase
{
    use RefreshDatabase;

    public function test_outside_range_rule_triggers_only_when_reading_is_outside_optimal_bounds(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $field = Field::factory()->create(['farm_id' => $farm->farm_id]);
        $device = Esp32Device::query()->create([
            'device_code' => 'ESP32-P0-01',
            'device_name' => 'Phase 0 Board',
            'status' => 'active',
        ]);

        Sanctum::actingAs($admin);
        $plainKey = $this->postJson("/api/v1/admin/devices/{$device->device_id}/keys")
            ->assertCreated()
            ->json('data.plain_key');

        $this->postJson('/api/v1/admin/agricultural-rules', [
            'rule_name' => 'Optimal Soil Range',
            'metric_type' => 'soil_humidity',
            'min_threshold' => 30,
            'max_threshold' => 70,
            'condition_type' => 'outside_range',
            'validation_status' => 'approved',
            'is_active' => true,
        ])->assertCreated();

        Sanctum::actingAs($farmer->user);
        $this->postJson("/api/v1/fields/{$field->field_id}/sensors", [
            'device_id' => $device->device_id,
            'serial_number' => 'SNS-P0-1',
            'sensor_type' => 'soil',
            'unit_of_measure' => '%',
        ])->assertCreated();

        // Reading inside optimal range (50%) must NOT trigger
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-P0-1',
                'client_event_id' => 'p0-ok-1',
                'soil_humidity' => 50.0,
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 0);

        // Reading outside optimal range (22%) MUST trigger
        $this->withHeader('X-Device-Key', $plainKey)
            ->postJson('/api/v1/device/readings', [
                'serial_number' => 'SNS-P0-1',
                'client_event_id' => 'p0-alert-1',
                'soil_humidity' => 22.0,
            ])->assertCreated()
            ->assertJsonPath('recommendations_created', 1);
    }

    public function test_admin_can_toggle_reference_is_active_without_422(): void
    {
        $admin = User::factory()->admin()->create();
        $ref = AgriculturalReference::query()->create([
            'title' => 'Coffee Pruning Guide',
            'reference_type' => 'general',
            'is_active' => true,
        ]);

        Sanctum::actingAs($admin);
        $this->patchJson("/api/v1/admin/references/{$ref->reference_id}", [
            'is_active' => false,
        ])->assertOk()
            ->assertJsonPath('data.is_active', false);
    }

    public function test_deleting_farm_with_fields_succeeds_and_blocking_children_return_409(): void
    {
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        Field::factory()->create(['farm_id' => $farm->farm_id]);

        Sanctum::actingAs($farmer->user);
        $this->deleteJson("/api/v1/farms/{$farm->farm_id}")
            ->assertOk();

        // Farm with linked product returns 409 instead of 500
        $farm2 = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        Product::factory()->create(['farm_id' => $farm2->farm_id]);

        $this->deleteJson("/api/v1/farms/{$farm2->farm_id}")
            ->assertStatus(409);
    }

    public function test_suspended_user_is_blocked_from_protected_routes_and_unapproved_reviews_404(): void
    {
        $farmer = Farmer::factory()->create();
        $token = $farmer->user->createToken('mobile')->plainTextToken;
        $farmer->user->update(['account_status' => 'suspended']);

        $this->withToken($token)
            ->getJson('/api/v1/farms')
            ->assertForbidden();

        // Logout remains allowed for suspended user
        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();

        $pendingProduct = Product::factory()->create(['publication_status' => 'pending']);
        $this->getJson("/api/v1/products/{$pendingProduct->product_id}/reviews")
            ->assertNotFound();
    }

    public function test_diagnosis_client_event_id_deduplication_is_scoped_to_farm(): void
    {
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);

        DiseaseCaseLog::query()->create([
            'farm_id' => $farmA->farm_id,
            'detected_at' => now(),
            'confidence_score' => 0.9,
            'predicted_label' => 'Healthy',
            'client_event_id' => 'shared-client-evt',
        ]);

        // Farmer B submitting the same client_event_id must NOT receive Farmer A's diagnosis
        Sanctum::actingAs($farmerB->user);
        $res = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farmB->farm_id,
            'confidence_score' => 0.88,
            'predicted_label' => 'Healthy',
            'client_event_id' => 'shared-client-evt',
        ]);
        $this->assertNotEquals($farmA->farm_id, $res->json('data.farm_id'));
    }
}
