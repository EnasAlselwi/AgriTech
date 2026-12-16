<?php

namespace Tests\Feature;

use App\Models\Disease;
use App\Models\DiseaseCaseLog;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminEndpointsTest extends TestCase
{
    use RefreshDatabase;

    public function test_non_admins_are_forbidden_from_all_admin_dashboard_directory_and_report_endpoints(): void
    {
        $farmer = User::factory()->farmer()->create();
        Sanctum::actingAs($farmer);

        $endpoints = [
            '/api/v1/admin/dashboard/summary',
            '/api/v1/admin/users',
            '/api/v1/admin/farmers',
            '/api/v1/admin/reports/overview',
            '/api/v1/admin/reports/products',
            '/api/v1/admin/reports/diagnoses',
            '/api/v1/admin/reports/devices',
        ];

        foreach ($endpoints as $uri) {
            $this->getJson($uri)->assertForbidden();
        }
    }

    public function test_admin_dashboard_directory_pagination_filters_and_reports_return_expected_structures(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer1 = Farmer::factory()->create(['full_name' => 'Hassan Ibb']);
        $farmer2 = Farmer::factory()->create(['full_name' => 'Omar Sanaa']);
        $buyer = User::factory()->buyer()->create(['account_status' => 'suspended']);

        $farm1 = Farm::factory()->create(['farmer_id' => $farmer1->farmer_id, 'governorate' => 'Ibb']);
        $farm2 = Farm::factory()->create(['farmer_id' => $farmer2->farmer_id, 'governorate' => 'Sanaa']);
        $field1 = Field::factory()->create(['farm_id' => $farm1->farm_id]);
        $device = Esp32Device::factory()->create(['status' => 'active']);
        $sensor = Sensor::factory()->create(['field_id' => $field1->field_id, 'device_id' => $device->device_id]);

        SensorReading::query()->create([
            'sensor_id' => $sensor->sensor_id,
            'temperature' => 28.5,
            'air_humidity' => 55.0,
            'soil_humidity' => 40.0,
            'reading_timestamp' => '2026-12-03 10:00:00',
            'sync_status' => 'synced',
        ]);

        Product::factory()->approved($admin)->inCurrency('USD', 1000)->create(['farm_id' => $farm1->farm_id]);
        Product::factory()->inCurrency('YER', 200000)->create(['farm_id' => $farm2->farm_id]);

        $disease = Disease::query()->create(['name_ar' => 'صدأ البن', 'name_en' => 'Coffee Rust']);
        DiseaseCaseLog::query()->create([
            'farm_id' => $farm1->farm_id,
            'disease_id' => $disease->disease_id,
            'detected_at' => '2026-12-03 11:00:00',
            'confidence_score' => 0.91,
        ]);

        Sanctum::actingAs($admin);

        // 1. Dashboard summary
        $this->getJson('/api/v1/admin/dashboard/summary')
            ->assertOk()
            ->assertJsonPath('data.farmers_count', 2)
            ->assertJsonPath('data.products_approved', 1)
            ->assertJsonPath('data.products_pending', 1);

        // 2. Users pagination, filters & privacy (no password_hash or phone leaked in list)
        $usersRes = $this->getJson('/api/v1/admin/users?role=buyer&account_status=suspended&per_page=10')
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.user_id', $buyer->user_id);

        $this->assertArrayNotHasKey('password_hash', $usersRes->json('data.0'));
        $this->assertArrayNotHasKey('phone', $usersRes->json('data.0'));

        // 3. Farmers directory & governorate filter
        $this->getJson('/api/v1/admin/farmers?governorate=Ibb&per_page=5')
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.full_name', 'Hassan Ibb');

        // 4. Date range validation rejects to_date < from_date
        $this->getJson('/api/v1/admin/reports/overview?from_date=2026-12-10&to_date=2026-12-01')
            ->assertUnprocessable();

        // 5. Reports overview, products, diagnoses, devices
        $this->getJson('/api/v1/admin/reports/overview?from_date=2026-12-01&to_date=2026-12-05')
            ->assertOk()
            ->assertJsonPath('data.readings_count', 1)
            ->assertJsonPath('data.diagnoses_count', 1)
            ->assertJsonPath('data.avg_temperature', 28.5);

        $this->getJson('/api/v1/admin/reports/products?currency=USD')
            ->assertOk()
            ->assertJsonPath('data.total_products', 1)
            ->assertJsonPath('data.by_status.approved', 1);

        $this->getJson("/api/v1/admin/reports/diagnoses?farm_id={$farm1->farm_id}")
            ->assertOk()
            ->assertJsonPath('data.total_diagnoses', 1)
            ->assertJsonPath('data.healthy_count', 0);

        $this->getJson('/api/v1/admin/reports/devices?from_date=2026-12-01&to_date=2026-12-05')
            ->assertOk()
            ->assertJsonPath('data.esp32_devices_total', 1)
            ->assertJsonPath('data.sensors_total', 1)
            ->assertJsonPath('data.readings_in_period', 1);
    }

    public function test_admin_management_endpoints_for_products_users_devices_diagnoses_and_rules(): void
    {
        $this->seed(\Database\Seeders\ExchangeRateSettingSeeder::class);

        $admin = User::factory()->admin()->create();
        $farmerUser = User::factory()->farmer()->create(['account_status' => 'active']);
        $farmer = Farmer::factory()->create(['user_id' => $farmerUser->user_id]);
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        $pendingProduct = Product::factory()->create([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Pending Harazi Coffee',
            'publication_status' => 'pending',
        ]);
        Product::factory()->create([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Approved Harazi Coffee',
            'publication_status' => 'approved',
        ]);

        $device = Esp32Device::factory()->create(['device_name' => 'Station A', 'status' => 'active']);
        $disease = Disease::query()->create([
            'name_ar' => 'مرض فطري',
            'name_en' => 'Fungal_Disease',
        ]);
        $caseLog = DiseaseCaseLog::query()->create([
            'farm_id' => $farm->farm_id,
            'disease_id' => $disease->disease_id,
            'confidence_score' => 0.91,
            'predicted_label' => 'Fungal_Disease',
            'detected_at' => now()->toDateTimeString(),
        ]);

        Sanctum::actingAs($admin);

        // 1. Admin products listing (supports filtering by pending/approved)
        $this->getJson('/api/v1/admin/products')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->getJson('/api/v1/admin/products?publication_status=pending')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.product_id', $pendingProduct->product_id);

        // 2. Admin user status update (suspends farmer & revokes tokens; blocks self-suspension)
        $farmerUser->createToken('mobile');
        $this->patchJson("/api/v1/admin/users/{$farmerUser->user_id}/status", [
            'account_status' => 'suspended',
        ])->assertOk()
            ->assertJsonPath('data.account_status', 'suspended');
        $this->assertDatabaseCount('personal_access_tokens', 0);

        $this->patchJson("/api/v1/admin/users/{$admin->user_id}/status", [
            'account_status' => 'suspended',
        ])->assertUnprocessable();

        // 3. Admin device update
        $this->patchJson("/api/v1/admin/devices/{$device->device_id}", [
            'device_name' => 'Station A Updated',
            'status' => 'maintenance',
        ])->assertOk()
            ->assertJsonPath('data.device_name', 'Station A Updated')
            ->assertJsonPath('data.status', 'maintenance');

        // 4. Admin diagnosis verification
        $this->patchJson("/api/v1/admin/diagnoses/{$caseLog->case_id}/verify", [
            'verification_status' => 'verified',
            'verification_note' => 'Confirmed by agronomist.',
        ])->assertOk()
            ->assertJsonPath('data.verification_status', 'verified')
            ->assertJsonPath('data.verified_by', $admin->user_id);

        // 5. Admin agricultural rule deletion
        $rule = \App\Models\AgriculturalRule::query()->create([
            'rule_name' => 'Temp Rule',
            'metric_type' => 'temperature',
            'min_threshold' => 15.0,
            'max_threshold' => 30.0,
        ]);
        $this->deleteJson("/api/v1/admin/agricultural-rules/{$rule->rule_id}")
            ->assertOk()
            ->assertJsonPath('success', true);
    }
}
