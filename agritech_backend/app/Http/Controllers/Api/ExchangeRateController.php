<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\ExchangeRateService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ExchangeRateController extends Controller
{
    public function __construct(
        private readonly ExchangeRateService $exchangeRates,
    ) {}

    public function show(): JsonResponse
    {
        $rate = $this->exchangeRates->getCurrentRate();

        return response()->json([
            'success' => true,
            'data' => [
                'exchange_rate_usd_to_yer' => $rate['rate_scaled'],
                'scale' => ExchangeRateService::RATE_SCALE,
                'effective_at' => $rate['effective_at']->toISOString(),
            ],
        ]);
    }

    public function update(Request $request): JsonResponse
    {
        $user = $request->user();

        if (! $user || ! $user->isAdmin()) {
            throw new AuthorizationException('Only administrators may update the exchange rate.');
        }

        $validated = $request->validate([
            'exchange_rate_usd_to_yer' => ['required', 'integer', 'min:1'],
        ]);

        $setting = $this->exchangeRates->updateRate(
            $user,
            (int) $validated['exchange_rate_usd_to_yer'],
        );

        return response()->json([
            'success' => true,
            'message' => 'Exchange rate updated successfully.',
            'data' => [
                'setting_key' => $setting->setting_key,
                'exchange_rate_usd_to_yer' => (int) $setting->setting_value,
                'scale' => ExchangeRateService::RATE_SCALE,
                'updated_by' => $setting->updated_by,
                'effective_at' => $setting->updated_at?->toISOString(),
            ],
        ]);
    }
}
