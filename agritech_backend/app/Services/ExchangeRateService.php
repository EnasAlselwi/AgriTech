<?php

namespace App\Services;

use App\Models\Setting;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;
use InvalidArgumentException;
use RuntimeException;

class ExchangeRateService
{
    public const SUPPORTED_CURRENCIES = ['USD', 'YER'];

    public const RATE_SCALE = Setting::EXCHANGE_RATE_SCALE; // 10,000

    public const QUANTITY_SCALE = 1000;

    /**
     * @return array{rate_scaled: int, effective_at: Carbon}
     */
    public function getCurrentRate(): array
    {
        $setting = Setting::query()
            ->where('setting_key', Setting::KEY_USD_TO_YER_RATE)
            ->first();

        if (! $setting || ! is_numeric($setting->setting_value)) {
            throw new RuntimeException('USD to YER exchange rate is not configured.');
        }

        $rateScaled = (int) $setting->setting_value;

        if ($rateScaled <= 0) {
            throw new RuntimeException('Configured USD to YER exchange rate must be positive.');
        }

        return [
            'rate_scaled' => $rateScaled,
            'effective_at' => $setting->updated_at ?? Carbon::now(),
        ];
    }

    public function updateRate(User $actor, int $rateScaled): Setting
    {
        if (! $actor->isAdmin()) {
            throw new AuthorizationException('Only administrators may update the exchange rate.');
        }

        if ($rateScaled <= 0) {
            throw new InvalidArgumentException('Exchange rate must be a positive integer scaled by 10,000.');
        }

        $setting = Setting::query()->firstOrNew([
            'setting_key' => Setting::KEY_USD_TO_YER_RATE,
        ]);

        $setting->fill([
            'setting_value' => (string) $rateScaled,
            'value_type' => 'number',
            'description' => 'USD to YER exchange rate scaled by 10,000 (e.g., 250.0000 => 2500000).',
            'is_public' => true,
            'updated_by' => $actor->user_id,
        ]);
        $setting->updated_at = Carbon::now();
        $setting->save();

        return $setting->refresh();
    }

    public function convertMinorUnits(int $amountMinor, string $fromCurrency, string $toCurrency, int $rateScaled): int
    {
        $this->assertSupportedCurrency($fromCurrency);
        $this->assertSupportedCurrency($toCurrency);

        if ($amountMinor < 0) {
            throw new InvalidArgumentException('Monetary amount must be non-negative.');
        }

        if ($rateScaled <= 0) {
            throw new InvalidArgumentException('Exchange rate must be positive.');
        }

        if ($fromCurrency === $toCurrency) {
            return $amountMinor;
        }

        if ($fromCurrency === 'USD' && $toCurrency === 'YER') {
            return intdiv($amountMinor * $rateScaled + intdiv(self::RATE_SCALE, 2), self::RATE_SCALE);
        }

        // YER -> USD (integer half-up rounding)
        return intdiv($amountMinor * self::RATE_SCALE + intdiv($rateScaled, 2), $rateScaled);
    }

    /**
     * @return array{original_currency: string, original_amount_minor: int, usd_minor: int, yer_minor: int, exchange_rate_usd_to_yer: int}
     */
    public function displayPrices(int $originalAmountMinor, string $originalCurrency, ?int $rateScaled = null): array
    {
        $this->assertSupportedCurrency($originalCurrency);

        $rate = $rateScaled ?? $this->getCurrentRate()['rate_scaled'];

        $usdMinor = $this->convertMinorUnits($originalAmountMinor, $originalCurrency, 'USD', $rate);
        $yerMinor = $this->convertMinorUnits($originalAmountMinor, $originalCurrency, 'YER', $rate);

        return [
            'original_currency' => $originalCurrency,
            'original_amount_minor' => $originalAmountMinor,
            'usd_minor' => $usdMinor,
            'yer_minor' => $yerMinor,
            'exchange_rate_usd_to_yer' => $rate,
        ];
    }

    public function calculateLineTotalMinor(int $scaledQuantity, int $unitPriceMinor): int
    {
        if ($scaledQuantity <= 0) {
            throw new InvalidArgumentException('Quantity must be positive.');
        }

        if ($unitPriceMinor < 0) {
            throw new InvalidArgumentException('Unit price must be non-negative.');
        }

        return intdiv($scaledQuantity * $unitPriceMinor + intdiv(self::QUANTITY_SCALE, 2), self::QUANTITY_SCALE);
    }

    public function assertSupportedCurrency(string $currency): void
    {
        if (! in_array($currency, self::SUPPORTED_CURRENCIES, true)) {
            throw new InvalidArgumentException("Unsupported currency '{$currency}'. Only USD and YER are supported.");
        }
    }
}
