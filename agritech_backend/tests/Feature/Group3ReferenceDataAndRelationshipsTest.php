<?php

namespace Tests\Feature;

use App\Models\Crop;
use App\Models\CropCategory;
use App\Models\CropVariety;
use App\Models\District;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Governorate;
use App\Models\User;
use Database\Seeders\ReferenceDataSeeder;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Group3ReferenceDataAndRelationshipsTest extends TestCase
{
    use RefreshDatabase;

    private function createUserWithRole(string $role, string $suffix): User
    {
        $user = User::query()->forceCreate([
            'username' => "g3_{$role}_{$suffix}",
            'first_name' => ucfirst($role),
            'last_name' => $suffix,
            'email' => "g3_{$role}_{$suffix}@agritech.test",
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

    public function test_seeded_geographic_hierarchy_covers_all_21_governorates_amanat_al_asimah_and_333_districts(): void
    {
        $this->seed(ReferenceDataSeeder::class);
        // Re-running seeder must be strictly idempotent (no duplicates)
        $this->seed(ReferenceDataSeeder::class);

        $this->assertSame(21, Governorate::query()->where('admin_type', Governorate::TYPE_GOVERNORATE)->count());
        $this->assertSame(1, Governorate::query()->where('admin_type', Governorate::TYPE_CAPITAL_MUNICIPALITY)->count());
        $this->assertSame(22, Governorate::query()->count());
        $this->assertSame(333, District::query()->where('is_official', true)->where('is_active', true)->count());

        // Exact PCGN Yemen Toponymic Factfile district counts across all 22 Admin-1 units (sum = 333)
        $expectedDistrictCounts = [
            'sanaa' => 16,
            'amanat_al_asimah' => 10,
            'ibb' => 20,
            'dhamar' => 12,
            'taiz' => 23,
            'hodeidah' => 26,
            'lahj' => 15,
            'aden' => 8,
            'abyan' => 11,
            'ad_dali' => 9,
            'al_bayda' => 20,
            'al_jawf' => 12,
            'al_mahrah' => 9,
            'al_mahwit' => 9,
            'amran' => 20,
            'hadramawt' => 28,
            'hajjah' => 31,
            'marib' => 14,
            'raymah' => 6,
            'sadah' => 15,
            'shabwah' => 17,
            'socotra' => 2,
        ];

        $this->assertSame(333, array_sum($expectedDistrictCounts));

        foreach ($expectedDistrictCounts as $code => $expectedCount) {
            $gov = Governorate::query()->where('code', $code)->firstOrFail();
            $this->assertSame(
                $expectedCount,
                $gov->activeDistricts()->count(),
                "Unexpected active official district count for {$code}"
            );
        }

        // Amanat Al-Asimah is a separate first-level unit (YE-SA / YE13) with 10 districts
        $capital = Governorate::query()->where('code', 'amanat_al_asimah')->firstOrFail();
        $this->assertSame('capital_municipality', $capital->admin_type);
        $this->assertSame('YE-SA', $capital->iso_code);
        $this->assertSame('YE13', $capital->pcode);

        $this->getJson('/api/v1/governorates?admin_type=governorate')
            ->assertOk()
            ->assertJsonCount(21, 'data');
        $this->getJson('/api/v1/governorates?admin_type=capital_municipality')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.code', 'amanat_al_asimah');

        $this->getJson("/api/v1/governorates/{$capital->governorate_id}/districts")
            ->assertOk()
            ->assertJsonCount(10, 'data');

        // Public /reference-data exposes all 22 units and 333 active districts
        $refRes = $this->getJson('/api/v1/reference-data')->assertOk();
        $this->assertCount(22, $refRes->json('data.governorates'));
        $totalReturnedDistricts = collect($refRes->json('data.governorates'))
            ->sum(fn (array $g) => count($g['districts']));
        $this->assertSame(333, $totalReturnedDistricts);

        // Single district belongs to exactly one governorate
        $utmah = District::query()->where('code', 'utmah')->firstOrFail();
        $dhamar = Governorate::query()->where('code', 'dhamar')->firstOrFail();
        $this->assertSame($dhamar->governorate_id, $utmah->governorate_id);

        // Read-by-ID endpoints return parent/child relationships & 404 on invalid IDs
        $this->getJson("/api/v1/governorates/{$dhamar->governorate_id}")
            ->assertOk()
            ->assertJsonPath('data.code', 'dhamar')
            ->assertJsonCount(12, 'data.active_districts');

        $this->getJson("/api/v1/districts/{$utmah->district_id}")
            ->assertOk()
            ->assertJsonPath('data.code', 'utmah')
            ->assertJsonPath('data.governorate.code', 'dhamar');

        // Cross-unit separation: Sana'a Governorate district cannot be attached to Amanat Al-Asimah
        $farmerUser = $this->createUserWithRole('farmer', 'cap1');
        $manakhah = District::query()->where('code', 'manakhah')->firstOrFail();
        $baniAlHarith = District::query()->where('pcode', 'YE1310')->firstOrFail();

        Sanctum::actingAs($farmerUser);
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Wrong Capital District',
            'governorate_id' => $capital->governorate_id,
            'district_id' => $manakhah->district_id,
        ])->assertUnprocessable()->assertJsonValidationErrors(['district_id']);

        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Bani Al Harith Farm',
            'governorate_id' => $capital->governorate_id,
            'district_id' => $baniAlHarith->district_id,
        ])->assertCreated()
            ->assertJsonPath('data.governorate_ref.code', 'amanat_al_asimah')
            ->assertJsonPath('data.governorate_ref.admin_type', 'capital_municipality')
            ->assertJsonPath('data.district_ref.pcode', 'YE1310');

        $this->getJson('/api/v1/governorates/999999')->assertNotFound();
        $this->getJson('/api/v1/governorates/999999/districts')->assertNotFound();
        $this->getJson('/api/v1/districts/999999')->assertNotFound();
    }

    public function test_farm_geographic_validation_and_sqlite_trigger_block_cross_governorate_districts(): void
    {
        $this->seed(ReferenceDataSeeder::class);

        $farmerUser = $this->createUserWithRole('farmer', 'geo1');
        $admin = $this->createUserWithRole('admin', 'geo1');
        $sanaa = Governorate::query()->where('code', 'sanaa')->firstOrFail();
        $dhamar = Governorate::query()->where('code', 'dhamar')->firstOrFail();
        $manakhah = District::query()->where('code', 'manakhah')->firstOrFail();
        $utmah = District::query()->where('code', 'utmah')->firstOrFail();

        Sanctum::actingAs($farmerUser);

        // 1. Valid governorate_id + matching district_id succeeds and syncs text columns + relations
        $created = $this->postJson('/api/v1/farms', [
            'farm_name' => 'Utmah Terrace Farm',
            'governorate_id' => $dhamar->governorate_id,
            'district_id' => $utmah->district_id,
            'address' => 'Upper Utmah Ridge',
        ])->assertCreated()
            ->assertJsonPath('data.governorate_id', $dhamar->governorate_id)
            ->assertJsonPath('data.district_id', $utmah->district_id)
            ->assertJsonPath('data.governorate', 'ذمار')
            ->assertJsonPath('data.district', 'مديرية عتمة')
            ->assertJsonPath('data.governorate_ref.code', 'dhamar')
            ->assertJsonPath('data.district_ref.code', 'utmah');

        $farmId = (int) $created->json('data.farm_id');

        // 2. Cross-governorate district (Sana'a gov + Dhamar district) is rejected with 422
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Invalid Geo Farm',
            'governorate_id' => $sanaa->governorate_id,
            'district_id' => $utmah->district_id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['district_id']);

        // 3. Invalid nonexistent geographic IDs rejected with 422
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Nonexistent Geo Farm',
            'governorate_id' => 99999,
            'district_id' => 88888,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['governorate_id', 'district_id']);

        // 4. PATCH changing governorate_id without updating district_id fails validation
        $this->patchJson("/api/v1/farms/{$farmId}", [
            'governorate_id' => $sanaa->governorate_id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['district_id']);

        // 5. PATCH updating both governorate_id and matching district_id succeeds
        $this->patchJson("/api/v1/farms/{$farmId}", [
            'governorate_id' => $sanaa->governorate_id,
            'district_id' => $manakhah->district_id,
        ])->assertOk()
            ->assertJsonPath('data.governorate_id', $sanaa->governorate_id)
            ->assertJsonPath('data.district_id', $manakhah->district_id)
            ->assertJsonPath('data.governorate', 'صنعاء')
            ->assertJsonPath('data.district', 'مديرية مناخة');

        // 6. Database-level SQLite trigger also rejects mismatched insert bypassing Laravel validation
        $this->expectException(QueryException::class);
        try {
            DB::table('farms')->insert([
                'farmer_id' => $farmerUser->farmer->farmer_id,
                'farm_name' => 'Bypass Trigger Attempt',
                'governorate' => 'صنعاء',
                'governorate_id' => $sanaa->governorate_id,
                'district' => 'مديرية عتمة',
                'district_id' => $utmah->district_id,
            ]);
        } finally {
            // 7. Admin cannot delete a district/governorate currently referenced by a farm (409 Conflict)
            Sanctum::actingAs($admin);
            $this->deleteJson("/api/v1/admin/reference-data/districts/{$manakhah->district_id}")
                ->assertStatus(409);
            $this->deleteJson("/api/v1/admin/reference-data/governorates/{$sanaa->governorate_id}")
                ->assertStatus(409);
            $this->assertDatabaseHas('farms', ['farm_id' => $farmId]);
        }
    }

    public function test_field_crop_and_variety_relationships_validation_and_optional_variety(): void
    {
        $this->seed(ReferenceDataSeeder::class);

        $farmerUser = $this->createUserWithRole('farmer', 'crop1');
        $admin = $this->createUserWithRole('admin', 'crop1');
        $sanaa = Governorate::query()->where('code', 'sanaa')->firstOrFail();
        $manakhah = District::query()->where('code', 'manakhah')->firstOrFail();
        $coffee = Crop::query()->where('code', 'yemeni_coffee')->firstOrFail();
        $udaini = CropVariety::query()->where('code', 'udaini')->firstOrFail();
        $category = CropCategory::query()->where('code', 'green')->firstOrFail();

        // Create a second crop with ZERO varieties to verify optional variety behavior
        $otherCrop = Crop::query()->create([
            'category_id' => $category->category_id,
            'code' => 'test_sorghum',
            'name_ar' => 'ذرة رفيعة',
            'name_en' => 'Sorghum',
            'is_active' => true,
            'sort_order' => 2,
        ]);

        // Reference API filtering & read-by-ID checks
        $this->getJson("/api/v1/crop-categories/{$category->category_id}")
            ->assertOk()
            ->assertJsonPath('data.code', 'green');
        $this->getJson("/api/v1/crop-categories/{$category->category_id}/crops")
            ->assertOk()
            ->assertJsonCount(2, 'data');
        $this->getJson("/api/v1/crops?category_id={$category->category_id}")
            ->assertOk()
            ->assertJsonCount(2, 'data');
        $this->getJson('/api/v1/crops?category_id=999999')->assertUnprocessable();
        $this->getJson("/api/v1/crops/{$coffee->crop_id}")
            ->assertOk()
            ->assertJsonPath('data.code', 'yemeni_coffee')
            ->assertJsonCount(7, 'data.active_varieties');
        $this->getJson("/api/v1/crop-varieties/{$udaini->variety_id}")
            ->assertOk()
            ->assertJsonPath('data.crop.code', 'yemeni_coffee');

        Sanctum::actingAs($farmerUser);
        $farm = Farm::query()->create([
            'farmer_id' => $farmerUser->farmer->farmer_id,
            'farm_name' => 'Haraz Coffee Farm',
            'governorate' => $sanaa->name_ar,
            'governorate_id' => $sanaa->governorate_id,
            'district' => $manakhah->name_ar,
            'district_id' => $manakhah->district_id,
        ]);

        // 1. Field with valid crop + belonging variety succeeds
        $field1 = $this->postJson("/api/v1/farms/{$farm->farm_id}/fields", [
            'field_name' => 'East Coffee Terrace',
            'area_value' => 1.25,
            'area_unit' => 'hectare',
            'crop_id' => $coffee->crop_id,
            'variety_id' => $udaini->variety_id,
        ])->assertCreated()
            ->assertJsonPath('data.crop_id', $coffee->crop_id)
            ->assertJsonPath('data.variety_id', $udaini->variety_id)
            ->assertJsonPath('data.crop.code', 'yemeni_coffee')
            ->assertJsonPath('data.variety.code', 'udaini')
            ->assertJsonPath('data.crop_type', 'عديني');

        $field1Id = (int) $field1->json('data.field_id');

        // 2. Crop without varieties can be selected cleanly with variety_id = null
        $this->postJson("/api/v1/farms/{$farm->farm_id}/fields", [
            'field_name' => 'South Grain Plot',
            'area_value' => 0.5,
            'area_unit' => 'hectare',
            'crop_id' => $otherCrop->crop_id,
            'variety_id' => null,
        ])->assertCreated()
            ->assertJsonPath('data.crop_id', $otherCrop->crop_id)
            ->assertJsonPath('data.variety_id', null)
            ->assertJsonPath('data.crop.code', 'test_sorghum');

        // 3. Field cannot select a variety belonging to a different crop (422)
        $this->postJson("/api/v1/farms/{$farm->farm_id}/fields", [
            'field_name' => 'Mismatched Plot',
            'crop_id' => $otherCrop->crop_id,
            'variety_id' => $udaini->variety_id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['variety_id']);

        // 4. PATCH switching crop_id without clearing incompatible variety_id is rejected (422)
        $this->patchJson("/api/v1/fields/{$field1Id}", [
            'crop_id' => $otherCrop->crop_id,
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['variety_id']);

        // 5. PATCH switching crop_id AND clearing variety_id = null succeeds
        $this->patchJson("/api/v1/fields/{$field1Id}", [
            'crop_id' => $otherCrop->crop_id,
            'variety_id' => null,
        ])->assertOk()
            ->assertJsonPath('data.crop_id', $otherCrop->crop_id)
            ->assertJsonPath('data.variety_id', null);

        // 6. Admin cannot delete a crop referenced by existing fields (409 Conflict)
        Sanctum::actingAs($admin);
        $this->deleteJson("/api/v1/admin/reference-data/crops/{$otherCrop->crop_id}")
            ->assertStatus(409);

        // 7. DB-level SQLite trigger blocks direct cross-crop variety insert
        $this->expectException(QueryException::class);
        DB::table('fields')->insert([
            'farm_id' => $farm->farm_id,
            'field_name' => 'Trigger Bypass Plot',
            'crop_id' => $otherCrop->crop_id,
            'variety_id' => $udaini->variety_id,
        ]);
    }

    public function test_farmer_farms_fields_ownership_and_admin_policies(): void
    {
        $this->seed(ReferenceDataSeeder::class);

        $farmerA = $this->createUserWithRole('farmer', 'ownA');
        $farmerB = $this->createUserWithRole('farmer', 'ownB');
        $admin = $this->createUserWithRole('admin', 'ownAdm');
        $buyer = $this->createUserWithRole('buyer', 'ownBuy');

        $ibb = Governorate::query()->where('code', 'ibb')->firstOrFail();
        $hubaysh = District::query()->where('code', 'hubaysh')->firstOrFail();
        $jiblah = District::query()->where('code', 'jiblah')->firstOrFail();
        $coffee = Crop::query()->where('code', 'yemeni_coffee')->firstOrFail();

        // Farmer A creates TWO farms; client-supplied farmer_id for Farmer B MUST be ignored
        Sanctum::actingAs($farmerA);
        $farm1 = $this->postJson('/api/v1/farms', [
            'farmer_id' => $farmerB->farmer->farmer_id,
            'farm_name' => 'Farmer A Farm 1',
            'governorate_id' => $ibb->governorate_id,
            'district_id' => $hubaysh->district_id,
        ])->assertCreated()
            ->assertJsonPath('data.farmer_id', $farmerA->farmer->farmer_id);

        $farm2 = $this->postJson('/api/v1/farms', [
            'farm_name' => 'Farmer A Farm 2',
            'governorate_id' => $ibb->governorate_id,
            'district_id' => $jiblah->district_id,
        ])->assertCreated()
            ->assertJsonPath('data.farmer_id', $farmerA->farmer->farmer_id);

        $farm1Id = (int) $farm1->json('data.farm_id');
        $farm2Id = (int) $farm2->json('data.farm_id');

        // Farmer A lists own farms -> sees both
        $this->getJson('/api/v1/farms')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        // Farmer A creates multiple fields in Farm 1
        $field1 = $this->postJson("/api/v1/farms/{$farm1Id}/fields", [
            'field_name' => 'Upper Terrace',
            'crop_id' => $coffee->crop_id,
        ])->assertCreated();

        $this->postJson("/api/v1/farms/{$farm1Id}/fields", [
            'field_name' => 'Lower Terrace',
            'crop_id' => $coffee->crop_id,
        ])->assertCreated();

        $field1Id = (int) $field1->json('data.field_id');

        // Farmer B cannot read, update, delete Farmer A's farm or attach/modify/delete fields on it
        Sanctum::actingAs($farmerB);
        $this->getJson('/api/v1/farms')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/farms/{$farm1Id}")->assertForbidden();
        $this->patchJson("/api/v1/farms/{$farm1Id}", ['farm_name' => 'Hijacked'])->assertForbidden();
        $this->deleteJson("/api/v1/farms/{$farm1Id}")->assertForbidden();
        $this->getJson("/api/v1/farms/{$farm1Id}/fields")->assertForbidden();
        $this->postJson("/api/v1/farms/{$farm1Id}/fields", [
            'field_name' => 'Injected Field',
            'crop_id' => $coffee->crop_id,
        ])->assertForbidden();
        $this->getJson("/api/v1/fields/{$field1Id}")->assertForbidden();
        $this->patchJson("/api/v1/fields/{$field1Id}", ['field_name' => 'Hijacked Field'])->assertForbidden();
        $this->deleteJson("/api/v1/fields/{$field1Id}")->assertForbidden();

        // Buyer cannot list or create farms
        Sanctum::actingAs($buyer);
        $this->getJson('/api/v1/farms')->assertForbidden();
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Buyer Farm',
            'governorate_id' => $ibb->governorate_id,
            'district_id' => $hubaysh->district_id,
        ])->assertForbidden();

        // Admin can view all farms & fields per existing FarmPolicy/FieldPolicy, but cannot create farms
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/farms')->assertOk()->assertJsonCount(2, 'data');
        $this->getJson("/api/v1/farms/{$farm2Id}")->assertOk();
        $this->getJson("/api/v1/farms/{$farm1Id}/fields")->assertOk()->assertJsonCount(2, 'data');
        $this->getJson("/api/v1/fields/{$field1Id}")->assertOk();
        $this->postJson('/api/v1/farms', [
            'farm_name' => 'Admin Farm',
            'governorate_id' => $ibb->governorate_id,
            'district_id' => $hubaysh->district_id,
        ])->assertForbidden();

        // Admin directory supports filtering farmers by governorate_id
        $this->getJson("/api/v1/admin/farmers?governorate_id={$ibb->governorate_id}")
            ->assertOk()
            ->assertJsonCount(1, 'data');
    }
}
