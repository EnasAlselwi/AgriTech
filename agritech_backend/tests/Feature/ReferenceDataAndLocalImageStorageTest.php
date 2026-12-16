<?php

namespace Tests\Feature;

use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Database\Seeders\ReferenceDataSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ReferenceDataAndLocalImageStorageTest extends TestCase
{
    use RefreshDatabase;

    private function createUser(string $role, string $suffix): User
    {
        $user = User::query()->forceCreate([
            'username' => "{$role}_{$suffix}",
            'first_name' => ucfirst($role),
            'last_name' => $suffix,
            'email' => "{$role}_{$suffix}@agritech.test",
            'password_hash' => Hash::make('Password123!'),
            'phone' => '+96777'.str_pad((string) random_int(1000000, 9999999), 7, '0', STR_PAD_LEFT),
            'role' => $role,
            'account_status' => 'active',
            'registration_date' => now(),
        ]);

        if ($role === 'farmer') {
            Farmer::query()->create([
                'user_id' => $user->user_id,
                'full_name' => "{$user->first_name} {$user->last_name}",
            ]);
        }

        return $user;
    }

    public function test_public_reference_data_returns_seeded_bilingual_catalog(): void
    {
        $this->seed(ReferenceDataSeeder::class);

        $res = $this->getJson('/api/v1/reference-data');
        $res->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'data' => [
                    'governorates' => [['governorate_id', 'code', 'name_ar', 'name_en', 'districts']],
                    'crop_categories' => [['category_id', 'code', 'name_ar', 'name_en']],
                    'crops' => [['crop_id', 'code', 'name_ar', 'name_en', 'varieties']],
                ],
            ]);

        $sanaa = collect($res->json('data.governorates'))->firstWhere('code', 'sanaa');
        $this->assertNotNull($sanaa);
        $this->assertSame('صنعاء', $sanaa['name_ar']);
        $this->assertSame("Sana'a", $sanaa['name_en']);
        $this->assertGreaterThanOrEqual(4, count($sanaa['districts']));

        $districtsRes = $this->getJson("/api/v1/governorates/{$sanaa['governorate_id']}/districts");
        $districtsRes->assertOk()->assertJsonPath('success', true);
    }

    public function test_admin_can_manage_reference_data_while_farmer_is_forbidden(): void
    {
        $farmer = $this->createUser('farmer', 'ref1');
        $admin = $this->createUser('admin', 'ref1');

        Sanctum::actingAs($farmer);
        $this->postJson('/api/v1/admin/reference-data/governorates', [
            'code' => 'amran',
            'name_ar' => 'عمران',
            'name_en' => 'Amran',
        ])->assertForbidden();

        Sanctum::actingAs($admin);
        $createdGov = $this->postJson('/api/v1/admin/reference-data/governorates', [
            'code' => 'amran',
            'name_ar' => 'عمران',
            'name_en' => 'Amran',
            'sort_order' => 10,
        ])->assertCreated();

        $govId = $createdGov->json('data.governorate_id');

        $this->postJson('/api/v1/admin/reference-data/districts', [
            'governorate_id' => $govId,
            'code' => 'khamir',
            'name_ar' => 'خمر',
            'name_en' => 'Khamir',
        ])->assertCreated();

        $this->patchJson("/api/v1/admin/reference-data/governorates/{$govId}", [
            'is_active' => false,
        ])->assertOk()->assertJsonPath('data.is_active', false);

        // Inactive governorate must be excluded from public catalog
        $publicGovs = $this->getJson('/api/v1/governorates')->assertOk()->json('data');
        $this->assertNull(collect($publicGovs)->firstWhere('code', 'amran'));
    }

    public function test_product_multipart_image_stores_in_public_disk_and_cleans_up_on_delete(): void
    {
        Storage::fake('public');

        $farmerUser = $this->createUser('farmer', 'img1');
        $farmer = $farmerUser->farmer;
        $farm = Farm::query()->create([
            'farmer_id' => $farmer->farmer_id,
            'farm_name' => 'Haraz Farm',
            'governorate' => 'صنعاء',
            'district' => 'مديرية مناخة',
        ]);
        $product = Product::query()->forceCreate([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Harazi Lot',
            'price' => 2500,
            'currency' => 'USD',
            'available_quantity' => 10000,
            'unit_of_measure' => 'kg',
            'publication_status' => 'pending',
        ]);

        Sanctum::actingAs($farmerUser);
        $upload = $this->post("/api/v1/products/{$product->product_id}/images", [
            'image' => UploadedFile::fake()->image('coffee.jpg', 320, 240),
            'is_primary' => true,
        ]);

        $upload->assertCreated()->assertJsonPath('success', true);
        $url = $upload->json('data.image_url');
        $imageId = $upload->json('data.image_id');
        $this->assertStringStartsWith('/storage/products/', $url);

        $relativePath = substr($url, strlen('/storage/'));
        Storage::disk('public')->assertExists($relativePath);

        $this->deleteJson("/api/v1/products/{$product->product_id}/images/{$imageId}")
            ->assertOk();

        Storage::disk('public')->assertMissing($relativePath);
    }

    public function test_diagnosis_image_is_stored_privately_and_enforces_owner_or_admin_access(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $farmer1 = $this->createUser('farmer', 'dx1');
        $farmer2 = $this->createUser('farmer', 'dx2');
        $admin = $this->createUser('admin', 'dx1');

        $farm = Farm::query()->create([
            'farmer_id' => $farmer1->farmer->farmer_id,
            'farm_name' => 'Ibb Farm',
            'governorate' => 'إب',
            'district' => 'مديرية ذي السفال',
        ]);

        Sanctum::actingAs($farmer1);
        $created = $this->post('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'confidence_score' => 0.94,
            'predicted_label' => 'Miner',
            'image' => UploadedFile::fake()->image('leaf.jpg', 224, 224),
        ]);

        $created->assertCreated()->assertJsonPath('success', true);
        $caseId = $created->json('data.case_id');
        $storedPath = $created->json('data.image_url');
        $this->assertStringStartsWith('private:diagnoses/', $storedPath);

        $relativePath = substr($storedPath, strlen('private:'));
        Storage::disk('local')->assertExists($relativePath);
        Storage::disk('public')->assertMissing($relativePath);

        // Owner can download private diagnosis image
        $this->get("/api/v1/diagnoses/{$caseId}/image")->assertOk();

        // Another farmer is forbidden
        Sanctum::actingAs($farmer2);
        $this->get("/api/v1/diagnoses/{$caseId}/image")->assertForbidden();

        // Admin is allowed
        Sanctum::actingAs($admin);
        $this->get("/api/v1/diagnoses/{$caseId}/image")->assertOk();

        // Deletion cleans up private file
        Sanctum::actingAs($farmer1);
        $this->deleteJson("/api/v1/diagnoses/{$caseId}")->assertOk();
        Storage::disk('local')->assertMissing($relativePath);
    }
}
