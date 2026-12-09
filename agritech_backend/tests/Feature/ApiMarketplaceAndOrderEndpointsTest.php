<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\User;
use App\Services\ExchangeRateService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ApiMarketplaceAndOrderEndpointsTest extends TestCase
{
    use RefreshDatabase;

    public function test_full_agrimarket_product_moderation_cart_order_stock_and_review_http_flow(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000); // 250.0000 YER/USD

        $farmer1 = Farmer::factory()->create();
        $farmer2 = Farmer::factory()->create();
        $farm1 = Farm::factory()->create(['farmer_id' => $farmer1->farmer_id]);
        $farm2 = Farm::factory()->create(['farmer_id' => $farmer2->farmer_id]);
        $buyer = Buyer::factory()->create();

        // Farmer 1 creates USD product (starts as pending, hidden from public)
        Sanctum::actingAs($farmer1->user);
        $p1Id = $this->postJson('/api/v1/products', [
            'farm_id' => $farm1->farm_id,
            'product_name' => 'Harazi Natural Coffee',
            'price' => 1000, // $10.00
            'currency' => 'USD',
            'available_quantity' => 5000, // 5.000 kg
            'unit_of_measure' => 'kg',
        ])->assertCreated()
            ->assertJsonPath('data.publication_status', 'pending')
            ->assertJsonPath('data.published_at', null)
            ->json('data.product_id');

        // Direct product image upload & primary swap
        $this->postJson("/api/v1/products/{$p1Id}/images", [
            'image_url' => 'https://storage.googleapis.com/agritech/p1-a.jpg',
            'is_primary' => true,
        ])->assertCreated();

        $this->postJson("/api/v1/products/{$p1Id}/images", [
            'image_url' => 'https://storage.googleapis.com/agritech/p1-b.jpg',
            'is_primary' => true,
        ])->assertCreated();

        $this->assertDatabaseCount('product_images', 2);

        // Public catalog hides pending product
        $this->getJson('/api/v1/products')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/products/{$p1Id}")->assertNotFound();

        // Farmer 2 creates one USD product and one YER product
        Sanctum::actingAs($farmer2->user);
        $p2UsdId = $this->postJson('/api/v1/products', [
            'farm_id' => $farm2->farm_id,
            'product_name' => 'Matari Coffee',
            'price' => 2000, // $20.00
            'currency' => 'USD',
            'available_quantity' => 4000,
            'unit_of_measure' => 'kg',
        ])->assertCreated()->json('data.product_id');

        $p2YerId = $this->postJson('/api/v1/products', [
            'farm_id' => $farm2->farm_id,
            'product_name' => 'Sidr Honey',
            'price' => 500000, // 5000.00 YER
            'currency' => 'YER',
            'available_quantity' => 3000,
            'unit_of_measure' => 'kg',
        ])->assertCreated()->json('data.product_id');

        // Admin approves all three products
        Sanctum::actingAs($admin);
        foreach ([$p1Id, $p2UsdId, $p2YerId] as $pid) {
            $this->patchJson("/api/v1/admin/products/{$pid}/moderation", [
                'publication_status' => 'approved',
                'moderation_note' => 'Approved for AgriMarket',
            ])->assertOk()
                ->assertJsonPath('data.publication_status', 'approved');
        }

        // Public catalog shows approved products with dual USD + YER display prices
        $this->getJson("/api/v1/products/{$p1Id}")
            ->assertOk()
            ->assertJsonPath('data.display_prices.usd_minor', 1000)
            ->assertJsonPath('data.display_prices.yer_minor', 250000);

        // Buyer adds Farmer 1 USD product & Farmer 2 USD product to cart
        Sanctum::actingAs($buyer->user);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p1Id, 'quantity' => 2000])->assertCreated();
        $this->postJson('/api/v1/cart/items', ['product_id' => $p2UsdId, 'quantity' => 1000])->assertCreated();

        // Mixing YER product into USD cart is rejected with 422
        $this->postJson('/api/v1/cart/items', ['product_id' => $p2YerId, 'quantity' => 1000])
            ->assertUnprocessable();

        // Convert cart to multi-farmer reservation order
        $orderRes = $this->postJson('/api/v1/reservation-orders/from-cart', [
            'reservation_expires_at' => now()->addDays(2)->toISOString(),
            'description' => 'Pickup next week',
        ])->assertCreated()
            ->assertJsonPath('data.currency', 'USD')
            ->assertJsonPath('data.total_price', 4000) // $20 + $20
            ->assertJsonPath('data.exchange_rate_usd_to_yer', 2500000)
            ->assertJsonPath('data.order_status', 'pending');

        $orderId = $orderRes->json('data.reservation_order_id');
        $details = collect($orderRes->json('data.details'));
        $detail1Id = $details->firstWhere('product_id', $p1Id)['order_detail_id'];
        $detail2Id = $details->firstWhere('product_id', $p2UsdId)['order_detail_id'];

        // Farmer 1 sees ONLY their own order details
        Sanctum::actingAs($farmer1->user);
        $this->getJson('/api/v1/farmer/order-details')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.order_detail_id', $detail1Id);

        // Farmer 1 cannot update Farmer 2's item
        $this->patchJson("/api/v1/order-details/{$detail2Id}/status", ['item_status' => 'confirmed'])
            ->assertForbidden();

        // Farmer 1 confirms and completes item 1
        $this->patchJson("/api/v1/order-details/{$detail1Id}/status", ['item_status' => 'confirmed'])
            ->assertOk()
            ->assertJsonPath('data.reservation_order.order_status', 'confirmed');

        $this->patchJson("/api/v1/order-details/{$detail1Id}/status", ['item_status' => 'completed'])
            ->assertOk()
            ->assertJsonPath('data.reservation_order.order_status', 'confirmed'); // item 2 still pending (Rule 4)

        // Buyer can review Farmer 1's completed product immediately, but NOT Farmer 2's pending product
        Sanctum::actingAs($buyer->user);
        $this->postJson("/api/v1/products/{$p1Id}/reviews", [
            'reservation_order_id' => $orderId,
            'rating_stars' => 5,
            'comment' => 'Excellent aroma',
        ])->assertCreated();

        $this->postJson("/api/v1/products/{$p2UsdId}/reviews", [
            'reservation_order_id' => $orderId,
            'rating_stars' => 4,
        ])->assertUnprocessable();

        // Buyer cancels Farmer 2's pending item => header resolves to completed (Rule 5)
        $this->patchJson("/api/v1/order-details/{$detail2Id}/status", ['item_status' => 'cancelled'])
            ->assertOk()
            ->assertJsonPath('data.reservation_order.order_status', 'completed');

        // Farmer 1 editing approved product returns it to pending
        Sanctum::actingAs($farmer1->user);
        $this->patchJson("/api/v1/products/{$p1Id}", ['price' => 1200])
            ->assertOk()
            ->assertJsonPath('data.publication_status', 'pending')
            ->assertJsonPath('data.published_at', null);
    }
}
