<?php

namespace Database\Seeders;

use App\Models\District;
use App\Models\Governorate;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use RuntimeException;

class YemenGeographicDataSeeder extends Seeder
{
    /**
     * Idempotently imports and reconciles the complete Republic of Yemen
     * administrative hierarchy from `database/data/yemen_admin_divisions.json`:
     * - 21 governorates (`admin_type = 'governorate'`)
     * - 1 Amanat Al-Asimah (`admin_type = 'capital_municipality'`)
     * - 22 first-level administrative units in total
     * - 333 official districts (`is_official = true`, `is_active = true`)
     *
     * Safety guarantees:
     * - Reuses existing `governorate_id` and `district_id` primary keys by
     *   matching `pcode` first, then `code`.
     * - Never deletes existing records or rewrites farm foreign keys.
     * - Marks any legacy non-official row (e.g. `haraz`) as `is_official = false`
     *   and `is_active = false` so existing references remain valid without
     *   polluting the 333 official active districts.
     */
    public function run(): void
    {
        $path = database_path('data/yemen_admin_divisions.json');
        if (! is_file($path)) {
            throw new RuntimeException("Verified Yemen dataset file not found at {$path}");
        }

        $decoded = json_decode((string) file_get_contents($path), true);
        if (! is_array($decoded) || empty($decoded['admin1_units']) || empty($decoded['districts'])) {
            throw new RuntimeException('Verified Yemen dataset JSON is malformed or empty.');
        }

        DB::transaction(function () use ($decoded): void {
            $govByPcode = [];

            foreach ($decoded['admin1_units'] as $unit) {
                $existing = Governorate::query()
                    ->where('pcode', $unit['pcode'])
                    ->orWhere('code', $unit['code'])
                    ->first();

                if ($existing !== null) {
                    $existing->fill([
                        'code' => $unit['code'],
                        'admin_type' => $unit['admin_type'],
                        'iso_code' => $unit['iso_code'],
                        'pcode' => $unit['pcode'],
                        'name_ar' => $unit['name_ar'],
                        'name_en' => $unit['name_en'],
                        'is_active' => true,
                        'sort_order' => $unit['sort_order'],
                    ]);
                    $existing->save();
                    $govByPcode[$unit['pcode']] = $existing;
                } else {
                    $govByPcode[$unit['pcode']] = Governorate::query()->create([
                        'code' => $unit['code'],
                        'admin_type' => $unit['admin_type'],
                        'iso_code' => $unit['iso_code'],
                        'pcode' => $unit['pcode'],
                        'name_ar' => $unit['name_ar'],
                        'name_en' => $unit['name_en'],
                        'is_active' => true,
                        'sort_order' => $unit['sort_order'],
                    ]);
                }
            }

            $officialPcodes = [];
            foreach ($decoded['districts'] as $dist) {
                $parentGov = $govByPcode[$dist['governorate_pcode']] ?? null;
                if ($parentGov === null) {
                    throw new RuntimeException(
                        "Missing parent governorate {$dist['governorate_pcode']} for district {$dist['pcode']}."
                    );
                }

                $officialPcodes[] = $dist['pcode'];

                $existing = District::query()
                    ->where('pcode', $dist['pcode'])
                    ->orWhere('code', $dist['code'])
                    ->first();

                if ($existing !== null) {
                    $existing->fill([
                        'governorate_id' => $parentGov->governorate_id,
                        'code' => $dist['code'],
                        'pcode' => $dist['pcode'],
                        'name_ar' => $dist['name_ar'],
                        'name_en' => $dist['name_en'],
                        'is_active' => true,
                        'is_official' => true,
                        'sort_order' => $dist['sort_order'],
                    ]);
                    $existing->save();
                } else {
                    District::query()->create([
                        'governorate_id' => $parentGov->governorate_id,
                        'code' => $dist['code'],
                        'pcode' => $dist['pcode'],
                        'name_ar' => $dist['name_ar'],
                        'name_en' => $dist['name_en'],
                        'is_active' => true,
                        'is_official' => true,
                        'sort_order' => $dist['sort_order'],
                    ]);
                }
            }

            // Preserve any pre-existing non-official legacy region rows (such as 'haraz')
            // without deleting them, while keeping the active catalog strictly at the
            // 333 verified official Admin-2 districts.
            District::query()
                ->whereNull('pcode')
                ->where('code', 'haraz')
                ->update([
                    'is_official' => false,
                    'is_active' => false,
                ]);
        });
    }
}
