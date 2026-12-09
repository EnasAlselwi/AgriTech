<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use App\Services\ReservationOrderService;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class OrdersExpireCommandTest extends TestCase
{
    use RefreshDatabase;

    public function test_orders_expire_command_expires_overdue_items_restores_confirmed_stock_and_is_idempotent(): void
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $buyer = Buyer::factory()->create();
        $farmer1 = Farmer::factory()->create();
        $farmer2 = Farmer::factory()->create();
        $farm1 = Farm::factory()->create(['farmer_id' => $farmer1->farmer_id]);
        $farm2 = Farm::factory()->create(['farmer_id' => $farmer2->farmer_id]);

        $p1 = Product::factory()->approved($admin)->inCurrency('USD', 1000)->create([
            'farm_id' => $farm1->farm_id,
            'available_quantity' => 5000,
        ]);
        $p2 = Product::factory()->approved($admin)->inCurrency('USD', 2000)->create([
            'farm_id' => $farm2->farm_id,
            'available_quantity' => 6000,
        ]);

        $cartService = app(CartService::class);
        $orderService = app(ReservationOrderService::class);

        // Order 1 (will become overdue): Item 1 confirmed (stock drops to 3000), Item 2 pending (stock stays 6000)
        $cartService->addItem($buyer, $p1, 2000);
        $cartService->addItem($buyer, $p2, 1000);
        $overdueOrder = $orderService->createFromCart($buyer, Carbon::now()->addHours(2));
        $d1 = $overdueOrder->details->firstWhere('product_id', $p1->product_id);
        $d2 = $overdueOrder->details->firstWhere('product_id', $p2->product_id);

        $orderService->transitionItemStatus($d1, 'confirmed', $farmer1->user);
        $this->assertSame(3000, $p1->fresh()->available_quantity);
        $this->assertSame(6000, $p2->fresh()->available_quantity);

        // Order 2 (overdue mixed): Item A completed, Item B confirmed (stock drops to 2000)
        $cartService->addItem($buyer, $p1->fresh(), 1000);
        $cartService->addItem($buyer, $p2->fresh(), 2000);
        $mixedOrder = $orderService->createFromCart($buyer, Carbon::now()->addHours(2));
        $m1 = $mixedOrder->details->firstWhere('product_id', $p1->product_id);
        $m2 = $mixedOrder->details->firstWhere('product_id', $p2->product_id);

        $orderService->transitionItemStatus($m1, 'confirmed', $farmer1->user);
        $orderService->transitionItemStatus($m1->fresh(), 'completed', $farmer1->user); // stock p1 now 2000
        $orderService->transitionItemStatus($m2, 'confirmed', $farmer2->user); // stock p2 now 4000

        // Order 3 (NOT overdue): future expiration
        $cartService->addItem($buyer, $p2->fresh(), 1000);
        $futureOrder = $orderService->createFromCart($buyer, Carbon::now()->addDays(5));

        // Backdate overdue orders' timestamps safely (keeping reservation_expires_at > order_date CHECK valid)
        $overdueOrder->update([
            'order_date' => Carbon::now()->subHours(5)->toDateTimeString(),
            'reservation_expires_at' => Carbon::now()->subMinute()->toDateTimeString(),
        ]);
        $mixedOrder->update([
            'order_date' => Carbon::now()->subHours(5)->toDateTimeString(),
            'reservation_expires_at' => Carbon::now()->subMinute()->toDateTimeString(),
        ]);

        // Run orders:expire first time
        $this->artisan('orders:expire')
            ->expectsOutput('Expired 3 item(s) across 2 order(s); restored stock for 2 confirmed item(s).')
            ->assertExitCode(0);

        // Verify overdueOrder: both items expired, header = expired; p1 stock restored (+2000 => 4000), p2 pending item didn't add stock
        $this->assertSame('expired', $overdueOrder->fresh()->order_status);
        $this->assertSame('expired', $d1->fresh()->item_status);
        $this->assertSame('expired', $d2->fresh()->item_status);

        // Verify mixedOrder: m1 stays completed, m2 expired (p2 stock restored +2000 => 6000), header = completed (Rule 5)
        $this->assertSame('completed', $m1->fresh()->item_status);
        $this->assertSame('expired', $m2->fresh()->item_status);
        $this->assertSame('completed', $mixedOrder->fresh()->order_status);

        // Verify exact stock after restorations: p1 = 5000 - 1000(completed m1) = 4000; p2 = 6000 (all confirmed expired)
        $this->assertSame(4000, $p1->fresh()->available_quantity);
        $this->assertSame(6000, $p2->fresh()->available_quantity);

        // Future order untouched
        $this->assertSame('pending', $futureOrder->fresh()->order_status);

        // Repeated execution MUST be 100% idempotent (0 expired, 0 duplicate stock restoration)
        $this->artisan('orders:expire')
            ->expectsOutput('Expired 0 item(s) across 0 order(s); restored stock for 0 confirmed item(s).')
            ->assertExitCode(0);

        $this->assertSame(4000, $p1->fresh()->available_quantity);
        $this->assertSame(6000, $p2->fresh()->available_quantity);
    }

    public function test_orders_expire_command_is_registered_in_laravel_schedule(): void
    {
        $events = app(Schedule::class)->events();
        $found = collect($events)->contains(
            fn ($event): bool => str_contains((string) $event->command, 'orders:expire')
        );

        $this->assertTrue($found, 'orders:expire command must be registered in Laravel Schedule.');
    }
}
