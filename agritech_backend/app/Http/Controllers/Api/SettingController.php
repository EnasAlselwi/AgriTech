<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shared\UpdateSettingsRequest;
use App\Models\Setting;
use App\Services\ExchangeRateService;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

class SettingController extends Controller
{
    public function __construct(
        private readonly ExchangeRateService $exchangeRates,
    ) {}

    public function index(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => Setting::query()->orderBy('setting_key')->get(),
        ]);
    }

    public function update(UpdateSettingsRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $admin = $request->user();
        $saved = [];

        DB::transaction(function () use ($request, $admin, &$saved): void {
            foreach ($request->validated('settings') as $item) {
                if ($item['setting_key'] === Setting::KEY_USD_TO_YER_RATE) {
                    $val = $item['setting_value'] ?? null;
                    if (! is_numeric($val) || (int) $val <= 0 || (string) (int) $val !== trim((string) $val)) {
                        throw ValidationException::withMessages([
                            'settings' => ['usd_to_yer_exchange_rate must be a positive integer scaled by 10,000.'],
                        ]);
                    }
                    $saved[] = $this->exchangeRates->updateRate($admin, (int) $val);

                    continue;
                }

                $saved[] = Setting::query()->updateOrCreate(
                    ['setting_key' => $item['setting_key']],
                    [
                        'setting_value' => $item['setting_value'] ?? null,
                        'value_type' => $item['value_type'] ?? 'string',
                        'description' => $item['description'] ?? null,
                        'is_public' => $item['is_public'] ?? false,
                        'updated_by' => $admin->user_id,
                    ],
                );
            }
        });

        return response()->json([
            'success' => true,
            'data' => $saved,
        ]);
    }
}
