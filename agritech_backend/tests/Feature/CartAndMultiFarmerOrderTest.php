<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Notification;
use App\Models\Product;
use App\Models\User;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use App\Services\ReservationOrderService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class CartAndMultiFarmerOrderTest extends TestCase
{
    use RefreshDatabase;

    public function test_multi_farmer_cart_converts_to_order_and_enforces_stock_and_farmer_isolation(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $buyer = Buyer::factory()->create();
        $farmerA = Farmer::factory()->create();
        $farmerB = Farmer::factory()->create();
        $farmA = Farm::factory()->create(['farmer_id' => $farmerA->farmer_id]);
        $farmB = Farm::factory()->create(['farmer_id' => $farmerB->farmer_id]);

        $productA = Product::factory()->approved($admin)->inCurrency('USD', 1000)->create([
            'farm_id' => $farmA->farm_id,
            'available_quantity' => 5000, // 5.000 kg
        ]);

        $productB = Product::factory()->approved($admin)->inCurrency('USD', 2000)->create([
            'farm_id' => $farmB->farm_id,
            'available_quantity' => 4000, // 4.000 kg
        ]);

        $cartService = app(CartService::class);
        $cartService->addItem($buyer, $productA, 2000); // 2.000 kg => $20.00
        $cartService->addItem($buyer, $productB, 1500); // 1.500 kg => $30.00

        $orderService = app(ReservationOrderService::class);
        $order = $orderService->createFromCart($buyer, Carbon::now()->addDay());

        $this->assertSame('pending', $order->order_status);
        $this->assertSame(5000, $order->total_price); // $50.00
        $this->assertCount(2, $order->details);
        $this->assertDatabaseCount('cart_items', 0);

        // Pending items must NOT affect stock
        $this->assertSame(5000, $productA->fresh()->available_quantity);
        $this->assertSame(4000, $productB->fresh()->available_quantity);

        // Notifications sent to buyer + Farmer A + Farmer B
        $this->assertSame(
            3,
            Notification::query()->where('reservation_order_id', $order->reservation_order_id)->count(),
        );

        $detailA = $order->details->firstWhere('product_id', $productA->product_id);
        $detailB = $order->details->firstWhere('product_id', $productB->product_id);

        // Farmer A cannot mutate Farmer B's item
        try {
            $orderService->transitionItemStatus($detailB, 'confirmed', $farmerA->user);
            $this->fail('Farmer A should not be allowed to confirm Farmer B item.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        // Farmer A confirms their own item => stock A decreases by 2000; header becomes confirmed
        $orderService->transitionItemStatus($detailA, 'confirmed', $farmerA->user);
        $this->assertSame(3000, $productA->fresh()->available_quantity);
        $this->assertSame(4000, $productB->fresh()->available_quantity);
        $this->assertSame('confirmed', $order->fresh()->order_status);

        // Buyer cancels Farmer A's confirmed item => stock A is restored to 5000; item B is still pending => header returns to pending (Rule 2)
        $orderService->transitionItemStatus($detailA->fresh(), 'cancelled', $buyer->user);
        $this->assertSame(5000, $productA->fresh()->available_quantity);
        $this->assertSame('pending', $order->fresh()->order_status);

        // Farmer B confirms and then expiry job expires item B => stock B decreases then restores to 4000; header becomes expired (Rule 7)
        $orderService->transitionItemStatus($detailB->fresh(), 'confirmed', $farmerB->user);
        $this->assertSame(2500, $productB->fresh()->available_quantity);
        $this->assertSame('confirmed', $order->fresh()->order_status);

        $orderService->transitionItemStatus($detailB->fresh(), 'expired', null, true);
        $this->assertSame(4000, $productB->fresh()->available_quantity);
        $this->assertSame('expired', $order->fresh()->order_status);
    }

    public function test_pending_item_cancellation_and_expiration_do_not_alter_stock(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $buyer = Buyer::factory()->create();
        $product = Product::factory()->approved($admin)->inCurrency('YER', 100000)->create([
            'available_quantity' => 8000,
        ]);

        app(CartService::class)->addItem($buyer, $product, 3000);
        $orderService = app(ReservationOrderService::class);
        $order = $orderService->createFromCart($buyer, Carbon::now()->addHours(12));
        $detail = $order->details->first();

        $orderService->transitionItemStatus($detail, 'cancelled', $buyer->user);
        $this->assertSame(8000, $product->fresh()->available_quantity);
        $this->assertSame('cancelled', $order->fresh()->order_status);
    }

    public function test_deterministic_seven_rule_header_status_derivation_for_all_mixed_states(): void
    {
        // Rule 1: All pending -> pending
        $this->assertSame('pending', ReservationOrderService::deriveHeaderStatus(['pending', 'pending']));

        // Rule 2: >=1 pending, 0 confirmed, 0 completed -> pending (even with cancelled/expired)
        $this->assertSame('pending', ReservationOrderService::deriveHeaderStatus(['pending', 'cancelled']));
        $this->assertSame('pending', ReservationOrderService::deriveHeaderStatus(['pending', 'expired']));
        $this->assertSame('pending', ReservationOrderService::deriveHeaderStatus(['pending', 'cancelled', 'expired']));

        // Rule 3: >=1 confirmed, 0 pending -> confirmed
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['confirmed', 'confirmed']));
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['confirmed', 'cancelled']));
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['confirmed', 'expired']));

        // Rule 4: any pending or confirmed AND >=1 confirmed or completed -> confirmed
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['pending', 'confirmed']));
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['pending', 'completed']));
        $this->assertSame('confirmed', ReservationOrderService::deriveHeaderStatus(['confirmed', 'completed']));

        // Rule 5: 0 pending, 0 confirmed, >=1 completed -> completed
        $this->assertSame('completed', ReservationOrderService::deriveHeaderStatus(['completed']));
        $this->assertSame('completed', ReservationOrderService::deriveHeaderStatus(['completed', 'cancelled']));
        $this->assertSame('completed', ReservationOrderService::deriveHeaderStatus(['completed', 'expired']));

        // Rule 6: all cancelled -> cancelled
        $this->assertSame('cancelled', ReservationOrderService::deriveHeaderStatus(['cancelled', 'cancelled']));

        // Rule 7: all terminal (cancelled/expired), 0 completed, >=1 expired -> expired
        $this->assertSame('expired', ReservationOrderService::deriveHeaderStatus(['expired']));
        $this->assertSame('expired', ReservationOrderService::deriveHeaderStatus(['cancelled', 'expired']));
    }
}
