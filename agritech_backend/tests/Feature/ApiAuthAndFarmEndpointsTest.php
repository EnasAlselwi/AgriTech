<?php

namespace Tests\Feature;

use App\Models\Farm;
use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ApiAuthAndFarmEndpointsTest extends TestCase
{
    use RefreshDatabase;

    public function test_register_login_profile_and_logout_endpoints(): void
    {
        // Admin role MUST NOT be registerable via public endpoint
        $this->postJson('/api/v1/auth/register', [
            'username' => 'bad_admin',
            'first_name' => 'Bad',
            'last_name' => 'Admin',
            'email' => 'badadmin@example.com',
            'password' => 'Secret1234',
            'phone' => '+967711111111',
            'role' => 'admin',
        ])->assertUnprocessable();

        // Register farmer
        $register = $this->postJson('/api/v1/auth/register', [
            'username' => 'ali_farmer',
            'first_name' => 'Ali',
            'last_name' => 'Saleh',
            'email' => 'ali@example.com',
            'password' => 'Secret1234',
            'phone' => '+967711111112',
            'role' => 'farmer',
        ])->assertCreated()
            ->assertJsonPath('data.user.role', 'farmer')
            ->assertJsonPath('data.user.farmer.full_name', 'Ali Saleh');

        $token = $register->json('data.token');
        $this->assertNotEmpty($token);

        // Authenticated /me and profile update
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'ali@example.com');

        $this->withToken($token)
            ->patchJson('/api/v1/users/me', ['first_name' => 'AliUpdated'])
            ->assertOk()
            ->assertJsonPath('data.first_name', 'AliUpdated');

        $this->withToken($token)
            ->patchJson('/api/v1/farmers/me', ['full_name' => 'Ali Saleh Farm Owner'])
            ->assertOk()
            ->assertJsonPath('data.full_name', 'Ali Saleh Farm Owner');

        // Login with valid credentials
        $this->postJson('/api/v1/auth/login', [
            'email' => 'ali@example.com',
            'password' => 'Secret1234',
        ])->assertOk()
            ->assertJsonStructure(['data' => ['token', 'user']]);

        // Suspended account cannot log in
        User::query()->where('email', 'ali@example.com')->update(['account_status' => 'suspended']);
        $this->postJson('/api/v1/auth/login', [
            'email' => 'ali@example.com',
            'password' => 'Secret1234',
        ])->assertForbidden();

        // Logout revokes current token
        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();
    }

    public function test_farmer_farms_and_fields_crud_enforces_ownership(): void
    {
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $buyer = User::factory()->buyer()->create();

        // Buyer cannot create farm
        Sanctum::actingAs($buyer);
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Unauthorized',
            'governorate' => 'Ibb',
            'district' => 'Hubaysh',
        ])->assertForbidden();

        // Farmer A creates farm & field
        Sanctum::actingAs($farmerA->user);
        $farmRes = $this->postJson('/api/v1/farms', [
            'farm_name' => 'Al-Jabal Coffee',
            'governorate' => 'Ibb',
            'district' => 'Hubaysh',
            'crop_type' => 'Coffee',
        ])->assertCreated();

        $farmId = $farmRes->json('data.farm_id');

        $fieldRes = $this->postJson("/api/v1/farms/{$farmId}/fields", [
            'field_name' => 'Terrace 1',
            'area_value' => 1.5,
            'area_unit' => 'hectare',
        ])->assertCreated();

        $fieldId = $fieldRes->json('data.field_id');

        // Duplicate field name in same farm is rejected
        $this->postJson("/api/v1/farms/{$farmId}/fields", [
            'field_name' => 'Terrace 1',
        ])->assertUnprocessable();

        // Farmer B cannot view/update/delete Farmer A's farm or field
        Sanctum::actingAs($farmerB->user);
        $this->getJson("/api/v1/farms/{$farmId}")->assertForbidden();
        $this->patchJson("/api/v1/farms/{$farmId}", ['farm_name' => 'Hacked'])->assertForbidden();
        $this->getJson("/api/v1/fields/{$fieldId}")->assertForbidden();
        $this->patchJson("/api/v1/fields/{$fieldId}", ['field_name' => 'Hacked'])->assertForbidden();
        $this->deleteJson("/api/v1/fields/{$fieldId}")->assertForbidden();

        // Farmer A updates and deletes field then farm
        Sanctum::actingAs($farmerA->user);
        $this->patchJson("/api/v1/fields/{$fieldId}", ['field_name' => 'Terrace North'])
            ->assertOk()
            ->assertJsonPath('data.field_name', 'Terrace North');

        $this->deleteJson("/api/v1/fields/{$fieldId}")->assertOk();
        $this->deleteJson("/api/v1/farms/{$farmId}")->assertOk();
        $this->assertDatabaseMissing('farms', ['farm_id' => $farmId]);
    }
}
