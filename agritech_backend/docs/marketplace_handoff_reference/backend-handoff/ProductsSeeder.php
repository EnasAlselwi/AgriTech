<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class ProductsSeeder extends Seeder
{
    /**
     * تعبئة منتجات البن اليمني الـ 8 المعتمدة في واجهة المتجر (mockData.js)
     * مع إنشاء حسابات ومزارع المزارعين المرتبطة وصور المنتجات وأصنافها.
     */
    public function run(): void
    {
        $now = now()->toDateTimeString();

        $products = [
            [
                'product_id' => 1,
                'product_name' => 'بن حراز مجفف طبيعي',
                'product_name_ar' => 'بن حراز مجفف طبيعي',
                'product_name_en' => 'Harazi Natural Sun-Dried',
                'category' => 'roasted',
                'category_label' => 'بن محمص مختص',
                'description' => 'محصول فاخر من أعالي قمم جبال حراز، مجفف بطريقة طبيعية تحت أشعة الشمس الجبلية ليمنح إيحاءات التوت البري والشوكولاتة الداكنة والعسل الجبلي.',
                'price' => 22.00,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص متوسط',
                'agricultural_region' => 'حراز - اليمن',
                'badge' => 'محاصيل مختصة',
                'is_reservable' => 1,
                'farmer_name' => 'مزرعة الجبل',
                'image_url' => '/images/coffee-1.jpg',
            ],
            [
                'product_id' => 2,
                'product_name' => 'بن مطري إكسترا تحميص هوائي',
                'product_name_ar' => 'بن مطري إكسترا تحميص هوائي',
                'product_name_en' => 'Matari Extra Air-Roasted',
                'category' => 'matari',
                'category_label' => 'محاصيل مطري',
                'description' => 'أحد أعرق أصناف البن اليمني من وديان بني مطر التاريخية. قوام ممتلئ غني وحمضية فاكهية متوازنة مع نوتات التين المجفف والكراميل.',
                'price' => 26.50,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص متوسط خفيف',
                'agricultural_region' => 'بني مطر - صنعاء',
                'badge' => 'الأكثر طلباً',
                'is_reservable' => 1,
                'farmer_name' => 'مزارع وادي السيل',
                'image_url' => '/images/coffee-2.jpg',
            ],
            [
                'product_id' => 3,
                'product_name' => 'بن يافعي أخضر نيء كرزي',
                'product_name_ar' => 'بن يافعي أخضر نيء كرزي',
                'product_name_en' => 'Yafai Raw Green Cherry',
                'category' => 'green',
                'category_label' => 'بن أخضر خام',
                'description' => 'حبوب بن يافعي خضراء نقية 100% مختارة بعناية فائقة من مدرجات يافع المرتفعة، معدة للمحامص والمختصين الراغبين في التحميص الطازج.',
                'price' => 34.00,
                'available_quantity' => 50,
                'weight' => '1 كجم',
                'processing_method' => 'أخضر نيء (غير محمص)',
                'agricultural_region' => 'يافع - لحج',
                'badge' => 'بن أخضر فاخر',
                'is_reservable' => 0,
                'farmer_name' => 'تعاونية حمومة الزراعية',
                'image_url' => '/images/coffee-3.jpg',
            ],
            [
                'product_id' => 4,
                'product_name' => 'خلطة الأصالة التراثية الفاخرة',
                'product_name_ar' => 'خلطة الأصالة التراثية الفاخرة',
                'product_name_en' => 'Heritage Reserve Blend',
                'category' => 'blends',
                'category_label' => 'خلطات خاصة',
                'description' => 'توليفة متناغمة تجمع بين نكهات البن الحرازي الغني وقوام البن المطري الفاخر، مثالية لتحضير القهوة العربية والاسبريسو.',
                'price' => 19.50,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص داكن',
                'agricultural_region' => 'مزيج حرازي ومطري',
                'badge' => 'خلطة مميزة',
                'is_reservable' => 0,
                'farmer_name' => 'اتحاد المزارعين المستقلين',
                'image_url' => '/images/coffee-4.jpg',
            ],
            [
                'product_id' => 5,
                'product_name' => 'بن حرازي لاهابي معالجة لاهوائية',
                'product_name_ar' => 'بن حرازي لاهابي معالجة لاهوائية',
                'product_name_en' => 'Harazi Lahabi Anaerobic Microlot',
                'category' => 'haraz',
                'category_label' => 'محاصيل حراز',
                'description' => 'محصول تجريبي نادر خضع لتخمير لاهوائي دقيق في براميل محكمة الإغلاق، يبرز نكهات الفراولة المجففة وحلوى المشمش والياسمين.',
                'price' => 30.00,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص خفيف فلتر',
                'agricultural_region' => 'حراز - قرية اللاهاب',
                'badge' => 'إصدار محدود',
                'is_reservable' => 1,
                'farmer_name' => 'مزرعة الشيخ صالح',
                'image_url' => '/images/coffee-5.jpg',
            ],
            [
                'product_id' => 6,
                'product_name' => 'بن آنسي أخضر نخب أول',
                'product_name_ar' => 'بن آنسي أخضر نخب أول',
                'product_name_en' => 'Anisi Prime Grade Green',
                'category' => 'green',
                'category_label' => 'بن أخضر خام',
                'description' => 'حبوب بن خضراء منتقاة حبة حبة من مزارع بلاد آنس الخصبة، رطوبة متزنة ومعالجة عسلية نظيفة تضمن نتائج تحميص استثنائية.',
                'price' => 31.00,
                'available_quantity' => 50,
                'weight' => '1 كجم',
                'processing_method' => 'أخضر نيء (غير محمص)',
                'agricultural_region' => 'آنس - ذمار',
                'badge' => 'محصول جديد',
                'is_reservable' => 1,
                'farmer_name' => 'مزارع مدرجات آنس',
                'image_url' => '/images/coffee-6.jpg',
            ],
            [
                'product_id' => 7,
                'product_name' => 'بن برعي تحميص أومني فلتر واسبريسو',
                'product_name_ar' => 'بن برعي تحميص أومني فلتر واسبريسو',
                'product_name_en' => 'Bura\'i Omni Roast (Filter & Espresso)',
                'category' => 'roasted',
                'category_label' => 'بن محمص مختص',
                'description' => 'من محمية جبل برع الطبيعية على ارتفاعات شاهقة وسط الضباب الدائم. مذاق معتدل وحلاوة سكر بني واضحة مع لمسات التوابل الخفيفة.',
                'price' => 24.00,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص متوسط',
                'agricultural_region' => 'جبل برع - الحديدة',
                'badge' => 'عضوي معتمد',
                'is_reservable' => 0,
                'farmer_name' => 'جمعية برع الحرفية',
                'image_url' => '/images/coffee-7.jpg',
            ],
            [
                'product_id' => 8,
                'product_name' => 'بن إسمعيلي مطري مسلوبي',
                'product_name_ar' => 'بن إسمعيلي مطري مسلوبي',
                'product_name_en' => 'Ismaili Matari Masloobi',
                'category' => 'matari',
                'category_label' => 'محاصيل مطري',
                'description' => 'سلالة إسماعيلية نادرة ومعالجة مجففة نقية، تمنح حمضية زهرية عطرية أنيقة وإيحاءات الخوخ والبرغموت لرواد القهوة المختصة المقطرة.',
                'price' => 28.00,
                'available_quantity' => 50,
                'weight' => '250 جرام',
                'processing_method' => 'تحميص خفيف فلتر',
                'agricultural_region' => 'بني مطر - حقل المسلوب',
                'badge' => 'نادر ومختص',
                'is_reservable' => 1,
                'farmer_name' => 'مزرعة الحاج قاسم',
                'image_url' => '/images/coffee-8.jpg',
            ],
        ];

        DB::transaction(function () use ($products, $now) {
            // 1) ضمان وجود مستخدم ومزارع افتراضي ومزرعة لكل محصول عند غياب بيانات سابقة
            $farmIdByFarmer = [];

            foreach ($products as $index => $item) {
                $farmerName = $item['farmer_name'];

                if (!isset($farmIdByFarmer[$farmerName])) {
                    $seq = count($farmIdByFarmer) + 1;
                    $username = 'yemen_farmer_' . $seq;
                    $email = 'farmer' . $seq . '@agritech-coffee.ye';
                    $phone = '77010000' . $seq;

                    $existingUser = DB::table('users')->where('username', $username)->first();
                    if ($existingUser) {
                        $userId = $existingUser->user_id;
                    } else {
                        $userId = DB::table('users')->insertGetId([
                            'username' => $username,
                            'first_name' => $farmerName,
                            'last_name' => 'للبن اليمني',
                            'email' => $email,
                            'password_hash' => Hash::make('Farmer@2026!'),
                            'phone' => $phone,
                            'role' => 'farmer',
                            'registration_date' => $now,
                            'created_at' => $now,
                            'updated_at' => $now,
                        ], 'user_id');
                    }

                    $existingFarmer = DB::table('farmers')->where('user_id', $userId)->first();
                    if ($existingFarmer) {
                        $farmerId = $existingFarmer->farmer_id;
                    } else {
                        $farmerId = DB::table('farmers')->insertGetId([
                            'user_id' => $userId,
                            'full_name' => $farmerName,
                            'created_at' => $now,
                            'updated_at' => $now,
                        ], 'farmer_id');
                    }

                    $existingFarm = DB::table('farms')->where('farmer_id', $farmerId)->first();
                    if ($existingFarm) {
                        $farmId = $existingFarm->farm_id;
                    } else {
                        $regionParts = explode('-', $item['agricultural_region']);
                        $governorate = trim($regionParts[1] ?? $regionParts[0]);
                        $district = trim($regionParts[0]);

                        $farmId = DB::table('farms')->insertGetId([
                            'user_id' => $userId,
                            'farmer_id' => $farmerId,
                            'farm_name' => $farmerName,
                            'governorate' => $governorate,
                            'district' => $district,
                            'address' => $item['agricultural_region'],
                            'crop_type' => 'بن عربي يمني',
                            'created_at' => $now,
                            'updated_at' => $now,
                        ], 'farm_id');
                    }

                    $farmIdByFarmer[$farmerName] = $farmId;
                }

                $farmId = $farmIdByFarmer[$farmerName];
                $productId = $item['product_id'];

                // 2) إدخال أو تحديث سجل المنتج في جدول products
                DB::table('products')->updateOrInsert(
                    ['product_id' => $productId],
                    [
                        'farm_id' => $farmId,
                        'product_name' => $item['product_name'],
                        'product_name_ar' => $item['product_name_ar'],
                        'product_name_en' => $item['product_name_en'],
                        'description' => $item['description'],
                        'price' => $item['price'],
                        'available_quantity' => $item['available_quantity'],
                        'published_at' => $now,
                        'processing_method' => $item['processing_method'],
                        'agricultural_region' => $item['agricultural_region'],
                        'weight' => $item['weight'],
                        'badge' => $item['badge'],
                        'is_reservable' => $item['is_reservable'],
                        'deleted_at' => null,
                        'created_at' => $now,
                        'updated_at' => $now,
                    ]
                );

                // 3) إدخال أو تحديث التصنيف/الصنف في جدول product_categories
                DB::table('product_categories')->updateOrInsert(
                    [
                        'product_id' => $productId,
                        'variety_name' => $item['category'],
                    ],
                    [
                        'variety_description' => $item['category_label'],
                        'created_at' => $now,
                        'updated_at' => $now,
                    ]
                );

                // 4) إدخال أو تحديث الصورة الأساسية في جدول product_images (صورة أساسية واحدة فقط لكل منتج)
                DB::table('product_images')->updateOrInsert(
                    [
                        'product_id' => $productId,
                        'is_primary' => 1,
                    ],
                    [
                        'variety_id' => null,
                        'image_url' => $item['image_url'],
                        'created_at' => $now,
                        'updated_at' => $now,
                    ]
                );
            }
        });
    }
}
