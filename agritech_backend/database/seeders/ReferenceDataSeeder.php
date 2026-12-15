<?php

namespace Database\Seeders;

use App\Models\Crop;
use App\Models\CropCategory;
use App\Models\CropVariety;
use Illuminate\Database\Seeder;

class ReferenceDataSeeder extends Seeder
{
    /**
     * Seeds verified bilingual geographic reference data (via YemenGeographicDataSeeder:
     * 21 governorates, 1 Amanat Al-Asimah, 333 official districts) and preserves
     * existing crop categories, crops, and coffee varieties unchanged.
     */
    public function run(): void
    {
        $this->call(YemenGeographicDataSeeder::class);

        $categories = [
            ['code' => 'roasted', 'name_ar' => 'بن محمص مختص', 'name_en' => 'Specialty Roasted', 'sort_order' => 1],
            ['code' => 'green', 'name_ar' => 'بن أخضر خام', 'name_en' => 'Raw Green Coffee', 'sort_order' => 2],
            ['code' => 'blends', 'name_ar' => 'خلطات خاصة', 'name_en' => 'Special Blends', 'sort_order' => 3],
            ['code' => 'haraz', 'name_ar' => 'محاصيل حراز', 'name_en' => 'Haraz Origins', 'sort_order' => 4],
            ['code' => 'matari', 'name_ar' => 'محاصيل مطري', 'name_en' => 'Matari Origins', 'sort_order' => 5],
        ];

        $catByCode = [];
        foreach ($categories as $cat) {
            $catByCode[$cat['code']] = CropCategory::query()->updateOrCreate(
                ['code' => $cat['code']],
                [
                    'name_ar' => $cat['name_ar'],
                    'name_en' => $cat['name_en'],
                    'is_active' => true,
                    'sort_order' => $cat['sort_order'],
                ],
            );
        }

        $yemeniCoffee = Crop::query()->updateOrCreate(
            ['code' => 'yemeni_coffee'],
            [
                'category_id' => $catByCode['green']->category_id,
                'name_ar' => 'البن اليمني',
                'name_en' => 'Yemeni Coffee',
                'is_active' => true,
                'sort_order' => 1,
            ],
        );

        $varieties = [
            ['code' => 'harazi_heirloom', 'name_ar' => 'بن حرازي أصيل', 'name_en' => 'Heirloom Harazi', 'sort_order' => 1],
            ['code' => 'udaini', 'name_ar' => 'عديني', 'name_en' => 'Udaini', 'sort_order' => 2],
            ['code' => 'dawairi', 'name_ar' => 'بن يمني دوائري', 'name_en' => 'Dawairi', 'sort_order' => 3],
            ['code' => 'matari', 'name_ar' => 'بن يمني مطري', 'name_en' => 'Matari', 'sort_order' => 4],
            ['code' => 'tuffahi', 'name_ar' => 'تفاحي', 'name_en' => 'Tuffahi', 'sort_order' => 5],
            ['code' => 'burai', 'name_ar' => 'برعي', 'name_en' => 'Burai', 'sort_order' => 6],
            ['code' => 'yafai_cherry', 'name_ar' => 'يافعي كرزي', 'name_en' => 'Yafai Cherry', 'sort_order' => 7],
        ];

        foreach ($varieties as $var) {
            CropVariety::query()->updateOrCreate(
                ['code' => $var['code']],
                [
                    'crop_id' => $yemeniCoffee->crop_id,
                    'name_ar' => $var['name_ar'],
                    'name_en' => $var['name_en'],
                    'is_active' => true,
                    'sort_order' => $var['sort_order'],
                ],
            );
        }
    }
}
