<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\Setting;
use App\Models\User;
use Database\Seeders\ExchangeRateSettingSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Group1IntegrationScenariosTest extends TestCase
{
    use RefreshDatabase;

    private function createUser(string $role, string $suffix, ?string $phone = null): User
    {
        $user = User::query()->forceCreate([
            'username' => "g1_{$role}_{$suffix}",
            'first_name' => ucfirst($role),
            'last_name' => $suffix,
            'email' => "g1_{$role}_{$suffix}@agritech.test",
            'password_hash' => Hash::make('Password123!'),
            'phone' => $phone,
            'role' => $role,
            'account_status' => 'active',
            'registration_date' => now(),
        ]);

        if ($role === 'farmer') {
            Farmer::query()->create([
                'user_id' => $user->user_id,
                'full_name' => "{$user->first_name} {$user->last_name}",
            ]);
        } elseif ($role === 'buyer') {
            Buyer::query()->create([
                'user_id' => $user->user_id,
                'buyer_name' => "{$user->first_name} {$user->last_name}",
                'profile_status' => $phone ? 'complete' : 'incomplete',
            ]);
        }

        return $user;
    }

    public function test_scenario_1_and_2_quantity_scaling_and_dynamic_exchange_rate_pricing(): void
    {
        $this->seed(ExchangeRateSettingSeeder::class);

        $farmerUser = $this->createUser('farmer', 's1', '+967771000101');
        $adminUser = $this->createUser('admin', 's1', '+967771000102');

        $farm = Farm::query()->create([
            'farmer_id' => $farmerUser->farmer->farmer_id,
            'farm_name' => 'Haraz Terrace Farm',
            'governorate' => 'صنعاء',
            'district' => 'مديرية مناخة',
        ]);

        // Scenario 1: Farmer creates product with quantity 2.5 kg => 2500 scaled
        Sanctum::actingAs($farmerUser);
        $created = $this->postJson('/api/v1/products', [
            'farm_id' => $farm->farm_id,
            'product_name' => 'Harazi Natural Lot',
            'description' => 'Sun-dried specialty lot',
            'price' => 2200, // $22.00
            'currency' => 'USD',
            'available_quantity' => 2500, // 2.5 kg
            'unit_of_measure' => 'kg',
            'processing_method' => 'Natural',
            'agricultural_region' => 'Haraz',
        ])->assertCreated();

        $productId = $created->json('data.product_id');
        $this->assertDatabaseHas('products', [
            'product_id' => $productId,
            'available_quantity' => 2500,
            'unit_of_measure' => 'kg',
        ]);

        // Approve product so it becomes publicly visible
        Sanctum::actingAs($adminUser);
        $this->patchJson("/api/v1/admin/products/{$productId}/moderation", [
            'publication_status' => 'approved',
        ])->assertOk();

        // Scenario 2: Verify initial rate (530.0000 or seeded rate) and dynamic update to 600.0000
        $initialRateRes = $this->getJson('/api/v1/settings/exchange-rate')
            ->assertOk()
            ->assertJsonStructure(['data' => ['exchange_rate_usd_to_yer', 'scale', 'effective_at']]);
        $this->assertSame(Setting::EXCHANGE_RATE_SCALE, $initialRateRes->json('data.scale'));

        $this->putJson('/api/v1/admin/settings/exchange-rate', [
            'exchange_rate_usd_to_yer' => 6000000, // 600.0000 YER/USD
        ])->assertOk();

        $updatedRateRes = $this->getJson('/api/v1/settings/exchange-rate')->assertOk();
        $this->assertSame(6000000, $updatedRateRes->json('data.exchange_rate_usd_to_yer'));

        $publicList = $this->getJson('/api/v1/products')->assertOk();
        $listed = collect($publicList->json('data'))->firstWhere('product_id', $productId);
        $this->assertNotNull($listed);
        $this->assertSame(2500, $listed['available_quantity']);
        $this->assertSame(2200, $listed['display_prices']['usd_minor']);
        // $22.00 * 600 YER = 13,200 YER = 1,320,000 minor units
        $this->assertSame(1320000, $listed['display_prices']['yer_minor']);
        $this->assertSame(6000000, $listed['display_prices']['exchange_rate_usd_to_yer']);
    }

    public function test_scenario_3_and_4_only_approved_visible_and_cart_reservation_checkout_workflow(): void
    {
        $this->seed(ExchangeRateSettingSeeder::class);

        $farmerUser = $this->createUser('farmer', 's4', '+967771000201');
        $adminUser = $this->createUser('admin', 's4', '+967771000202');
        $buyerUser = $this->createUser('buyer', 's4', '+967771000203');

        $farm = Farm::query()->create([
            'farmer_id' => $farmerUser->farmer->farmer_id,
            'farm_name' => 'Bani Matar Estate',
            'governorate' => 'صنعاء',
            'district' => 'مديرية بني مطر',
        ]);

        $approvedProduct = Product::query()->forceCreate([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Matari Washed',
            'price' => 2500, // $25.00
            'currency' => 'USD',
            'available_quantity' => 5000, // 5.0 kg
            'unit_of_measure' => 'kg',
            'processing_method' => 'Washed',
            'agricultural_region' => 'Bani Matar',
            'publication_status' => 'approved',
            'published_at' => now(),
        ]);

        // Unapproved pending product must NOT appear in public catalog
        Product::query()->forceCreate([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Pending Secret Lot',
            'price' => 1800,
            'currency' => 'USD',
            'available_quantity' => 3000,
            'unit_of_measure' => 'kg',
            'processing_method' => 'Natural',
            'publication_status' => 'pending',
        ]);

        // Scenario 3: Public marketplace returns ONLY approved products
        $catalog = $this->getJson('/api/v1/products')->assertOk()->json('data');
        $this->assertCount(1, $catalog);
        $this->assertSame($approvedProduct->product_id, $catalog[0]['product_id']);
        $this->assertSame('Washed', $catalog[0]['processing_method']);

        // Scenario 4: Buyer cart persistence + update + remove + checkout + duplicate guard
        Sanctum::actingAs($buyerUser);

        $added = $this->postJson('/api/v1/cart/items', [
            'product_id' => $approvedProduct->product_id,
            'quantity' => 2500, // 2.5 kg
        ])->assertCreated();
        $cartItemId = $added->json('data.cart_item_id');

        // Update persisted cart item to 1.5 kg (1500)
        $this->patchJson("/api/v1/cart/items/{$cartItemId}", [
            'quantity' => 1500,
        ])->assertOk();

        // Reload cart (simulates page refresh)
        $cart = $this->getJson('/api/v1/cart')->assertOk();
        $this->assertCount(1, $cart->json('data.items'));
        $this->assertSame(1500, $cart->json('data.items.0.quantity'));
        // 1.5 kg * $25.00 = $37.50 = 3750 minor
        $this->assertSame(3750, $cart->json('data.items.0.line_total_minor'));

        // Remove item & confirm empty
        $this->deleteJson("/api/v1/cart/items/{$cartItemId}")->assertOk();
        $this->assertCount(0, $this->getJson('/api/v1/cart')->assertOk()->json('data.items'));

        // Re-add 2.0 kg (2000) and complete checkout via POST /api/v1/reservation-orders
        $this->postJson('/api/v1/cart/items', [
            'product_id' => $approvedProduct->product_id,
            'quantity' => 2000,
        ])->assertCreated();

        $checkout = $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addHours(48)->toISOString(),
            'description' => 'Deliver to Sanaa roastery',
        ])->assertCreated();

        $checkout->assertJsonStructure([
            'success',
            'data' => [
                'reservation_order_id',
                'order_status',
                'currency',
                'total_price',
                'exchange_rate_usd_to_yer',
                'details' => [['order_detail_id', 'product_id', 'requested_quantity', 'unit_price', 'item_status']],
                'display_totals' => ['original_currency', 'original_amount_minor', 'usd_minor', 'yer_minor', 'exchange_rate_usd_to_yer'],
            ],
        ]);

        $this->assertSame('pending', $checkout->json('data.order_status'));
        $this->assertSame(5000, $checkout->json('data.total_price')); // 2.0 * $25.00 = $50.00
        $this->assertSame(2000, $checkout->json('data.details.0.requested_quantity'));
        $this->assertSame(2500, $checkout->json('data.details.0.unit_price'));

        // Repeated checkout immediately after succeeds in clearing cart, so second request MUST fail (422) without duplicate order
        $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addHours(48)->toISOString(),
        ])->assertStatus(422);

        $this->assertDatabaseCount('reservation_orders', 1);
    }
}
