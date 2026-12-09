<?php

namespace Database\Seeders;

use App\Models\Setting;
use Illuminate\Database\Seeder;

class ExchangeRateSettingSeeder extends Seeder
{
    public function run(): void
    {
        Setting::query()->updateOrCreate(
            ['setting_key' => Setting::KEY_USD_TO_YER_RATE],
            [
                'setting_value' => '2500000', // 250.0000 YER per 1 USD (scaled x10,000)
                'value_type' => 'number',
                'description' => 'USD to YER exchange rate scaled by 10,000 (display-only conversion).',
                'is_public' => true,
            ],
        );
    }
}
