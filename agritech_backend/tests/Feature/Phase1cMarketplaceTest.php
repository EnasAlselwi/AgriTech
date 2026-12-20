<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Cart;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\ProductImage;
use App\Models\User;
use Database\Seeders\ExchangeRateSettingSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class Phase1cMarketplaceTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(ExchangeRateSettingSeeder::class);
    }

    public function test_farmer_can_upload_compressed_product_image_set_primary_and_delete(): void
    {
        Storage::fake('public');

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $product = Product::factory()->create([
            'farm_id' => $farm->farm_id,
            'publication_status' => 'pending',
        ]);

        Sanctum::actingAs($farmer->user);

        $file = UploadedFile::fake()->image('coffee.png', 1600, 1200);
        $res = $this->post("/api/v1/products/{$product->product_id}/images", [
            'image' => $file,
            'is_primary' => true,
        ], ['Accept' => 'application/json']);

        $res->assertCreated()->assertJsonPath('data.is_primary', true);
        $url = $res->json('data.image_url');
        $imageId = $res->json('data.image_id');
        $this->assertStringStartsWith('/storage/products/', $url);
        $path = substr($url, strlen('/storage/'));
        Storage::disk('public')->assertExists($path);

        // Second image + setPrimary
        $img2 = ProductImage::query()->create([
            'product_id' => $product->product_id,
            'image_url' => '/storage/products/other.jpg',
            'is_primary' => false,
        ]);
        $this->patchJson("/api/v1/products/{$product->product_id}/images/{$img2->image_id}")
            ->assertOk()
            ->assertJsonPath('data.is_primary', true);

        // Delete product cleans up uploaded file
        $this->deleteJson("/api/v1/products/{$product->product_id}")->assertOk();
        Storage::disk('public')->assertMissing($path);
    }

    public function test_public_catalog_supports_search_filters_and_pagination(): void
    {
        Product::factory()->approved()->create([
            'product_name' => 'بن حرازي فاخر',
            'currency' => 'USD',
            'agricultural_region' => 'حراز، صنعاء',
            'price' => 2500,
            'available_quantity' => 50,
        ]);
        Product::factory()->approved()->create([
            'product_name' => 'بن يافعي',
            'currency' => 'YER',
            'agricultural_region' => 'يافع، لحج',
            'price' => 150000,
            'available_quantity' => 0,
        ]);

        $this->getJson('/api/v1/products?search=حرازي&currency=USD&in_stock=1&per_page=10')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('meta.total', 1);
    }

    public function test_moderation_and_order_transitions_create_notifications_and_buyer_can_bulk_cancel(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $product = Product::factory()->create([
            'farm_id' => $farm->farm_id,
            'publication_status' => 'pending',
            'available_quantity' => 100,
            'price' => 1000,
            'currency' => 'USD',
        ]);

        // Admin approves product -> farmer receives system notification
        Sanctum::actingAs($admin);
        $this->patchJson("/api/v1/admin/products/{$product->product_id}/moderation", [
            'publication_status' => 'approved',
        ])->assertOk();

        $this->assertDatabaseHas('notifications', [
            'user_id' => $farmer->user_id,
            'notification_type' => 'system',
            'reference_id' => $product->product_id,
        ]);

        // Buyer adds to cart & creates reservation order
        $buyer = Buyer::factory()->create();
        Sanctum::actingAs($buyer->user);
        $this->postJson('/api/v1/cart/items', [
            'product_id' => $product->product_id,
            'quantity' => 10,
        ])->assertCreated();

        $orderId = $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addDays(2)->toDateTimeString(),
        ])->assertCreated()->json('data.reservation_order_id');

        // Farmer views order details and confirms item -> buyer receives notification
        Sanctum::actingAs($farmer->user);
        $detailId = $this->getJson('/api/v1/farmer/order-details')
            ->assertOk()
            ->json('data.0.order_detail_id');

        $this->patchJson("/api/v1/order-details/{$detailId}/status", [
            'item_status' => 'confirmed',
        ])->assertOk();

        $this->assertDatabaseHas('notifications', [
            'user_id' => $buyer->user_id,
            'reservation_order_id' => $orderId,
            'title' => 'تحديث حالة الحجز',
        ]);

        // Buyer bulk cancels -> item cancelled & stock restored
        Sanctum::actingAs($buyer->user);
        $this->postJson("/api/v1/reservation-orders/{$orderId}/cancel")
            ->assertOk()
            ->assertJsonPath('data.order_status', 'cancelled');

        $this->assertSame(100, $product->fresh()->available_quantity);
    }
}
