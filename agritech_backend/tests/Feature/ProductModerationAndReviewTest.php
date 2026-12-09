<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use App\Services\ProductModerationService;
use App\Services\ProductReviewService;
use App\Services\ReservationOrderService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class ProductModerationAndReviewTest extends TestCase
{
    use RefreshDatabase;

    public function test_product_requires_admin_approval_and_editing_approved_product_resets_to_pending(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        // Newly created product defaults to pending with NULL published_at
        $product = Product::factory()->create([
            'farm_id' => $farm->farm_id,
            'publication_status' => 'pending',
            'published_at' => null,
        ]);

        $this->assertSame('pending', $product->publication_status);
        $this->assertNull($product->published_at);
        $this->assertCount(0, Product::approved()->get());

        // Non-admin cannot approve
        $moderation = app(ProductModerationService::class);
        try {
            $moderation->approve($farmer->user, $product);
            $this->fail('Farmer must not approve products.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        // Admin approves => publication_status = approved & published_at is set
        $moderation->approve($admin, $product, 'Verified quality');
        $product->refresh();
        $this->assertSame('approved', $product->publication_status);
        $this->assertNotNull($product->published_at);
        $this->assertSame($admin->user_id, $product->moderated_by);
        $this->assertCount(1, Product::approved()->get());

        // Internal stock update alone must NOT reset approval
        $product->available_quantity -= 1000;
        $product->save();
        $this->assertSame('approved', $product->fresh()->publication_status);

        // Editing substantive product details resets approved product back to pending & hides it publicly
        $product->price = 1500;
        $product->save();
        $product->refresh();
        $this->assertSame('pending', $product->publication_status);
        $this->assertNull($product->published_at);
        $this->assertCount(0, Product::approved()->get());
    }

    public function test_review_requires_completed_order_detail_prevents_duplicates_and_allows_repeat_across_orders(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $buyer = Buyer::factory()->create();
        $otherBuyer = Buyer::factory()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        $product = Product::factory()->approved($admin)->inCurrency('USD', 1000)->create([
            'farm_id' => $farm->farm_id,
            'available_quantity' => 10000,
        ]);

        $cartService = app(CartService::class);
        $orderService = app(ReservationOrderService::class);
        $reviewService = app(ProductReviewService::class);

        // First order
        $cartService->addItem($buyer, $product, 1000);
        $order1 = $orderService->createFromCart($buyer, Carbon::now()->addDay());
        $detail1 = $order1->details->first();

        // Cannot review while pending
        try {
            $reviewService->submitReview($buyer, $order1, $product, 5, 'Too early');
            $this->fail('Review must be rejected while order item is pending.');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }

        // Confirm and complete item 1
        $orderService->transitionItemStatus($detail1, 'confirmed', $farmer->user);
        $orderService->transitionItemStatus($detail1->fresh(), 'completed', $farmer->user);

        // Another buyer cannot review using buyer's order
        try {
            $reviewService->submitReview($otherBuyer, $order1, $product, 4, 'Not my order');
            $this->fail('Other buyer must not review using another buyer order.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        // Valid review on completed order 1
        $review1 = $reviewService->submitReview($buyer, $order1, $product, 5, 'Great coffee');
        $this->assertSame($order1->reservation_order_id, $review1->reservation_order_id);

        // Duplicate review for same product in same order is rejected
        try {
            $reviewService->submitReview($buyer, $order1, $product, 4, 'Duplicate');
            $this->fail('Duplicate review for same product in same order must fail.');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }

        // Second completed order for the SAME product by the SAME buyer => new review IS ALLOWED
        $cartService->addItem($buyer, $product->fresh(), 1000);
        $order2 = $orderService->createFromCart($buyer, Carbon::now()->addDay());
        $detail2 = $order2->details->first();
        $orderService->transitionItemStatus($detail2, 'confirmed', $farmer->user);
        $orderService->transitionItemStatus($detail2->fresh(), 'completed', $farmer->user);

        $review2 = $reviewService->submitReview($buyer, $order2, $product, 4, 'Consistent quality');
        $this->assertSame($order2->reservation_order_id, $review2->reservation_order_id);
        $this->assertDatabaseCount('product_reviews', 2);
    }
}
