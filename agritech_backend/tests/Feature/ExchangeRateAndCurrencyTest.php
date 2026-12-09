<?php

namespace Tests\Feature;

use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\Setting;
use App\Models\User;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use App\Services\ReservationOrderService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ExchangeRateAndCurrencyTest extends TestCase
{
    use RefreshDatabase;

    public function test_usd_and_yer_display_conversion_uses_exact_integer_half_up_rounding(): void
    {
        $service = app(ExchangeRateService::class);

        // 250.0000 YER per 1 USD (scaled x10,000 => 2,500,000)
        $this->assertSame(250000, $service->convertMinorUnits(1000, 'USD', 'YER', 2500000));
        $this->assertSame(1000, $service->convertMinorUnits(250000, 'YER', 'USD', 2500000));

        // Half-up rounding USD -> YER: $1.00 (100) * 530.2550 (5302550) => 530.255 => 53026 minor YER
        $this->assertSame(53026, $service->convertMinorUnits(100, 'USD', 'YER', 5302550));

        // Half-up rounding YER -> USD: 1.25 YER (125) / 250.0000 => $0.005 => $0.01 (1 cent)
        $this->assertSame(1, $service->convertMinorUnits(125, 'YER', 'USD', 2500000));

        // Line total calculation: 1.250 kg (1250) * $10.00 (1000) => $12.50 (1250 cents)
        $this->assertSame(1250, $service->calculateLineTotalMinor(1250, 1000));

        // Fractional rounding line total: 0.333 kg (333) * $10.00 (1000) => $3.33 (333 cents)
        $this->assertSame(333, $service->calculateLineTotalMinor(333, 1000));

        // Unsupported currency is rejected
        $this->expectException(InvalidArgumentException::class);
        $service->convertMinorUnits(1000, 'EUR', 'USD', 2500000);
    }

    public function test_only_admin_can_update_exchange_rate_and_rate_must_be_positive(): void
    {
        $admin = User::factory()->admin()->create();
        $farmer = User::factory()->farmer()->create();
        $service = app(ExchangeRateService::class);

        // Service-level admin check
        try {
            $service->updateRate($farmer, 2500000);
            $this->fail('Non-admin should not be allowed to update exchange rate.');
        } catch (AuthorizationException) {
            $this->assertTrue(true);
        }

        // Positive integer validation
        try {
            $service->updateRate($admin, 0);
            $this->fail('Zero exchange rate should be rejected.');
        } catch (InvalidArgumentException) {
            $this->assertTrue(true);
        }

        // HTTP Sanctum test for admin endpoint
        Sanctum::actingAs($farmer);
        $this->putJson('/api/v1/admin/settings/exchange-rate', [
            'exchange_rate_usd_to_yer' => 2600000,
        ])->assertForbidden();

        Sanctum::actingAs($admin);
        $this->putJson('/api/v1/admin/settings/exchange-rate', [
            'exchange_rate_usd_to_yer' => -10,
        ])->assertUnprocessable();

        $this->putJson('/api/v1/admin/settings/exchange-rate', [
            'exchange_rate_usd_to_yer' => 5300000,
        ])->assertOk()
            ->assertJsonPath('data.exchange_rate_usd_to_yer', 5300000)
            ->assertJsonPath('data.updated_by', $admin->user_id);

        $this->getJson('/api/v1/settings/exchange-rate')
            ->assertOk()
            ->assertJsonPath('data.exchange_rate_usd_to_yer', 5300000);

        $this->assertDatabaseHas('settings', [
            'setting_key' => Setting::KEY_USD_TO_YER_RATE,
            'setting_value' => '5300000',
            'updated_by' => $admin->user_id,
        ]);
    }

    public function test_cart_rejects_products_with_different_original_currencies(): void
    {
        $admin = User::factory()->admin()->create();
        $buyer = Buyer::factory()->create();
        $farm1 = Farm::factory()->create();
        $farm2 = Farm::factory()->create();

        $usdProduct = Product::factory()->approved($admin)->inCurrency('USD', 1500)->create([
            'farm_id' => $farm1->farm_id,
            'available_quantity' => 5000,
        ]);

        $yerProduct = Product::factory()->approved($admin)->inCurrency('YER', 300000)->create([
            'farm_id' => $farm2->farm_id,
            'available_quantity' => 5000,
        ]);

        $cartService = app(CartService::class);
        $cartService->addItem($buyer, $usdProduct, 1000);

        $this->expectException(ValidationException::class);
        $cartService->addItem($buyer, $yerProduct, 1000);
    }

    public function test_reservation_order_snapshots_exchange_rate_and_remains_stable_after_rate_updates(): void
    {
        $admin = User::factory()->admin()->create();
        $buyer = Buyer::factory()->create();
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        $exchangeRateService = app(ExchangeRateService::class);
        $exchangeRateService->updateRate($admin, 2500000); // 250.0000 YER/USD

        $product = Product::factory()->approved($admin)->inCurrency('USD', 2000)->create([ // $20.00
            'farm_id' => $farm->farm_id,
            'available_quantity' => 10000,
        ]);

        $cartService = app(CartService::class);
        $cartService->addItem($buyer, $product, 1500); // 1.500 kg => $30.00 (3000 cents)

        $orderService = app(ReservationOrderService::class);
        $order = $orderService->createFromCart($buyer, Carbon::now()->addDays(2));

        $this->assertSame('USD', $order->currency);
        $this->assertSame(3000, $order->total_price);
        $this->assertSame(2500000, $order->exchange_rate_usd_to_yer);
        $this->assertNotNull($order->exchange_rate_effective_at);

        $beforeDisplay = $orderService->displayOrderTotals($order);
        $this->assertSame(3000, $beforeDisplay['usd_minor']);
        $this->assertSame(750000, $beforeDisplay['yer_minor']); // 7,500.00 YER at 250.0000

        // Admin changes the live exchange rate to 600.0000 YER/USD
        $exchangeRateService->updateRate($admin, 6000000);

        $order->refresh();
        $afterDisplay = $orderService->displayOrderTotals($order);

        // Historical order snapshot and displayed conversion MUST NOT change
        $this->assertSame(3000, $order->total_price);
        $this->assertSame(2500000, $order->exchange_rate_usd_to_yer);
        $this->assertSame(750000, $afterDisplay['yer_minor']);

        // Live product display DOES reflect the new rate (2000 cents * 600 = 1,200,000 minor YER)
        $liveProductDisplay = $exchangeRateService->displayPrices($product->price, $product->currency);
        $this->assertSame(1200000, $liveProductDisplay['yer_minor']);
    }
}
