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
use Illuminate\Foundation\Console\ServeCommand;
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

    public function test_serve_command_passes_temp_env_vars_for_windows_file_uploads(): void
    {
        $this->assertContains('TMP', ServeCommand::$passthroughVariables);
        $this->assertContains('TEMP', ServeCommand::$passthroughVariables);
        $this->assertContains('TMPDIR', ServeCommand::$passthroughVariables);
        $this->assertContains('LOCALAPPDATA', ServeCommand::$passthroughVariables);
    }

    public function test_product_create_workflow_permissions_validation_and_approval_visibility(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $otherFarmer = Farmer::factory()->create();
        $buyer = Buyer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        $payload = [
            'farm_id' => $farm->farm_id,
            'product_name' => 'بن حرازي',
            'description' => 'محصول بن يمني مختار بعناية.',
            'price' => 150000,
            'currency' => 'YER',
            'available_quantity' => 5,
            'unit_of_measure' => 'kg',
            'processing_method' => 'بن مختص',
            'agricultural_region' => 'تعز - قدس',
            'client_event_id' => 'evt-harazi-001',
        ];

        // Guest -> 401
        $this->postJson('/api/v1/products', $payload)->assertUnauthorized();

        // Buyer -> 403
        Sanctum::actingAs($buyer->user);
        $this->postJson('/api/v1/products', $payload)->assertForbidden();

        // Admin cannot create products on behalf of farmers -> 403
        Sanctum::actingAs($admin);
        $this->postJson('/api/v1/products', $payload)->assertForbidden();

        // Other farmer cannot create product on someone else's farm -> 403
        Sanctum::actingAs($otherFarmer->user);
        $this->postJson('/api/v1/products', $payload)->assertForbidden();

        // Validation failure returns 422 with field errors
        Sanctum::actingAs($farmer->user);
        $this->postJson('/api/v1/products', [
            'farm_id' => $farm->farm_id,
            'product_name' => '',
            'price' => -10,
            'currency' => 'SAR',
            'available_quantity' => -1,
            'unit_of_measure' => 'invalid_unit',
        ])
            ->assertStatus(422)
            ->assertJsonValidationErrors([
                'product_name',
                'price',
                'currency',
                'available_quantity',
                'unit_of_measure',
            ]);

        // Valid creation without image -> 201 pending owned by farmer
        $createdRes = $this->postJson('/api/v1/products', $payload)
            ->assertCreated()
            ->assertJsonPath('data.product_name', 'بن حرازي')
            ->assertJsonPath('data.processing_method', 'بن مختص')
            ->assertJsonPath('data.available_quantity', 5)
            ->assertJsonPath('data.unit_of_measure', 'kg')
            ->assertJsonPath('data.price', 150000)
            ->assertJsonPath('data.currency', 'YER')
            ->assertJsonPath('data.publication_status', 'pending');

        $productId = (int) $createdRes->json('data.product_id');

        // Retrying with same client_event_id does not duplicate
        $this->postJson('/api/v1/products', $payload)
            ->assertOk()
            ->assertJsonPath('deduplicated', true)
            ->assertJsonPath('data.product_id', $productId);
        $this->assertDatabaseCount('products', 1);

        // Visible in farmer's list, hidden from public marketplace until approved
        $this->getJson('/api/v1/farmer/products')
            ->assertOk()
            ->assertJsonPath('data.0.product_id', $productId);
        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonPath('meta.total', 0);

        // Editing works and preserves ownership
        $this->patchJson("/api/v1/products/{$productId}", [
            'product_name' => 'بن حرازي فاخر',
            'available_quantity' => 7,
        ])
            ->assertOk()
            ->assertJsonPath('data.product_name', 'بن حرازي فاخر')
            ->assertJsonPath('data.available_quantity', 7);

        // Admin approves -> appears in public marketplace
        Sanctum::actingAs($admin);
        $this->patchJson("/api/v1/admin/products/{$productId}/moderation", [
            'publication_status' => 'approved',
        ])->assertOk();

        $this->getJson('/api/v1/products')
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.product_id', $productId);
    }
}
