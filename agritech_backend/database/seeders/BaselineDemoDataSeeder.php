<?php

namespace Database\Seeders;

use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalReference;
use App\Models\AgriculturalRule;
use App\Models\Disease;
use App\Models\DiseaseCaseLog;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\SupportTicket;
use App\Models\Treatment;
use App\Models\User;
use Illuminate\Database\Seeder;

// بذّار البيانات الأساسية التوضيحية: يهيّئ المراجع، الأمراض، المزارع، الحساسات، والمنتجات للاختبار والربط المحلي
// المدخلات: لا يوجد | المخرجات: سجلات أولية مضبوطة في قاعدة البيانات بالوحدات القياسية المعتمدة
class BaselineDemoDataSeeder extends Seeder
{
    /**
     * Seed baseline Yemeni coffee agriculture data for local UI integration and testing.
     */
    // الدالة الرئيسية لتشغيل البذر الأولي والتحقق من عدم تكرار السجلات
    public function run(): void
    {
        $admin = User::query()->where('email', 'admin@agritech.local')->first();
        $farmerUser = User::query()->where('email', 'farmer@agritech.local')->first();
        $farmer = $farmerUser
            ? Farmer::query()->where('user_id', $farmerUser->user_id)->first()
            : null;

        if (! $farmer) {
            return;
        }

        // 1. Agricultural References
        $refCoffee = AgriculturalReference::query()->firstOrCreate(
            ['title' => 'دليل زراعة وإدارة البن اليمني'],
            [
                'publisher' => 'مركز البحوث الزراعية - صنعاء',
                'source_url' => 'https://agritech.local/references/yemen-coffee',
                'publication_year' => 2025,
                'reference_type' => 'general',
                'notes' => 'مرجع ميداني لإدارة مزارع البن في المرتفعات اليمنية.',
                'is_active' => true,
            ],
        );

        $refDiseases = AgriculturalReference::query()->firstOrCreate(
            ['title' => 'أطلس أمراض أوراق البن وطرق المكافحة'],
            [
                'publisher' => 'منظمة الأغذية والزراعة (FAO)',
                'source_url' => 'https://agritech.local/references/coffee-diseases',
                'publication_year' => 2024,
                'reference_type' => 'disease',
                'notes' => 'تصنيف الأمراض الفطرية وحفار الأوراق وبروتوكولات الفحص.',
                'is_active' => true,
            ],
        );

        $refTreatments = AgriculturalReference::query()->firstOrCreate(
            ['title' => 'بروتوكولات المكافحة المتكاملة والعضوية للبن'],
            [
                'publisher' => 'الهيئة العامة للبحوث والإرشاد الزراعي',
                'source_url' => 'https://agritech.local/references/ipm-treatments',
                'publication_year' => 2025,
                'reference_type' => 'treatment',
                'notes' => 'توصيات الرش الوقائي والعلاجي الآمن لمحاصيل البن.',
                'is_active' => true,
            ],
        );

        // 2. Diseases & Treatments
        $fungalDisease = Disease::query()->firstOrCreate(
            ['name_en' => 'Fungal_Disease'],
            [
                'name_ar' => 'أمراض فطرية (صدأ وتبقع الأوراق)',
                'scientific_name' => 'Hemileia vastatrix / Cercospora',
                'description' => 'إصابة فطرية تظهر كبقع صفراء أو بنية على السطح السفلي والعلوي لأوراق البن.',
                'reference_id' => $refDiseases->reference_id,
            ],
        );

        $minerDisease = Disease::query()->firstOrCreate(
            ['name_en' => 'Miner'],
            [
                'name_ar' => 'حفار أوراق البن',
                'scientific_name' => 'Leucoptera coffeella',
                'description' => 'أنفاق متعرجة وجافة داخل نسيج الورقة تقلل من كفاءة التمثيل الضوئي.',
                'reference_id' => $refDiseases->reference_id,
            ],
        );

        $phomaDisease = Disease::query()->firstOrCreate(
            ['name_en' => 'Phoma'],
            [
                'name_ar' => 'تبقع الفوما',
                'scientific_name' => 'Phoma costarricensis',
                'description' => 'بقع داكنة عند حواف الأوراق تزداد في الأجواء الباردة والرطبة.',
                'reference_id' => $refDiseases->reference_id,
            ],
        );

        $copperTreatment = Treatment::query()->firstOrCreate(
            ['treatment_name' => 'رش وقائي بأكسيد النحاس الميكروني'],
            [
                'treatment_type' => 'chemical',
                'reference_id' => $refTreatments->reference_id,
            ],
        );

        $neemTreatment = Treatment::query()->firstOrCreate(
            ['treatment_name' => 'مستخلص زيت النيم العضوي'],
            [
                'treatment_type' => 'organic',
                'reference_id' => $refTreatments->reference_id,
            ],
        );

        $pruningTreatment = Treatment::query()->firstOrCreate(
            ['treatment_name' => 'تقليم الأفرع المصابة وتحسين التهوية'],
            [
                'treatment_type' => 'cultural',
                'reference_id' => $refCoffee->reference_id,
            ],
        );

        $fungalDisease->treatments()->syncWithoutDetaching([
            $copperTreatment->treatment_id,
            $pruningTreatment->treatment_id,
        ]);
        $minerDisease->treatments()->syncWithoutDetaching([
            $neemTreatment->treatment_id,
            $pruningTreatment->treatment_id,
        ]);
        $phomaDisease->treatments()->syncWithoutDetaching([
            $copperTreatment->treatment_id,
            $pruningTreatment->treatment_id,
        ]);

        // 3. Agricultural Rules
        $ruleSoil = AgriculturalRule::query()->firstOrCreate(
            ['rule_name' => 'حدود رطوبة التربة المثلى للبن'],
            [
                'metric_type' => 'soil_humidity',
                'min_threshold' => 30.0,
                'max_threshold' => 70.0,
            ],
        );

        AgriculturalRule::query()->firstOrCreate(
            ['rule_name' => 'نطاق درجة الحرارة الملائم لنمو البن'],
            [
                'metric_type' => 'temperature',
                'min_threshold' => 15.0,
                'max_threshold' => 28.0,
            ],
        );

        AgriculturalRule::query()->firstOrCreate(
            ['rule_name' => 'نطاق الرطوبة الجوية الملائم'],
            [
                'metric_type' => 'air_humidity',
                'min_threshold' => 40.0,
                'max_threshold' => 80.0,
            ],
        );

        // 4. Farms & Fields for Demo Farmer
        $farmHaraz = Farm::query()->firstOrCreate(
            ['farmer_id' => $farmer->farmer_id, 'farm_name' => 'مزرعة حراز للبن'],
            [
                'governorate' => 'صنعاء',
                'district' => 'مديرية مناخة',
                'address' => 'مدرجات حراز الشرقية',
            ],
        );

        $farmIbb = Farm::query()->firstOrCreate(
            ['farmer_id' => $farmer->farmer_id, 'farm_name' => 'مزرعة إب الجبلية'],
            [
                'governorate' => 'إب',
                'district' => 'مديرية ذي السفال',
                'address' => 'وادي بعدان السفلي',
            ],
        );

        $fieldEast = Field::query()->firstOrCreate(
            ['farm_id' => $farmHaraz->farm_id, 'field_name' => 'حقل البن الشرقي'],
            [
                'area_value' => 2.5,
                'area_unit' => 'hectare',
                'crop_type' => 'بن حرازي أصيل',
                'notes' => 'أشجار مثمرة عمر 7 سنوات',
            ],
        );

        $fieldNorth = Field::query()->firstOrCreate(
            ['farm_id' => $farmHaraz->farm_id, 'field_name' => 'حقل المدرجات الشمالي'],
            [
                'area_value' => 2.0,
                'area_unit' => 'hectare',
                'crop_type' => 'بن حرازي أصيل',
                'notes' => 'مدرجات عالية التهوية',
            ],
        );

        $fieldWest = Field::query()->firstOrCreate(
            ['farm_id' => $farmIbb->farm_id, 'field_name' => 'الحقل الغربي'],
            [
                'area_value' => 3.2,
                'area_unit' => 'hectare',
                'crop_type' => 'بن دوائري',
                'notes' => 'ري بالتنقيط',
            ],
        );

        // 5. ESP32 Devices, Sensors, Readings & Recommendations
        $deviceHaraz = Esp32Device::query()->firstOrCreate(
            ['device_code' => 'ESP32-HARAZ-01'],
            [
                'device_name' => 'محطة استشعار حراز الرئيسية',
                'status' => 'active',
            ],
        );

        $deviceIbb = Esp32Device::query()->firstOrCreate(
            ['device_code' => 'ESP32-IBB-02'],
            [
                'device_name' => 'محطة استشعار إب الجبلية',
                'status' => 'active',
            ],
        );

        $sensor1 = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-HRZ-001'],
            [
                'field_id' => $fieldEast->field_id,
                'device_id' => $deviceHaraz->device_id,
                'sensor_type' => 'DHT22 + Soil Moisture',
                'description' => 'حساس حرارة ورطوبة الجو والتربة - الحقل الشرقي',
                'unit_of_measure' => '°C / %',
                'status' => 'active',
                'installation_date' => '2026-10-01',
            ],
        );

        $sensor2 = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-HRZ-002'],
            [
                'field_id' => $fieldNorth->field_id,
                'device_id' => $deviceHaraz->device_id,
                'sensor_type' => 'DHT22 + Soil Moisture',
                'description' => 'حساس المدرجات الشمالي',
                'unit_of_measure' => '°C / %',
                'status' => 'active',
                'installation_date' => '2026-10-05',
            ],
        );

        $sensor3 = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-IBB-001'],
            [
                'field_id' => $fieldWest->field_id,
                'device_id' => $deviceIbb->device_id,
                'sensor_type' => 'DHT22 + Soil Moisture',
                'description' => 'حساس الحقل الغربي - إب',
                'unit_of_measure' => '°C / %',
                'status' => 'active',
                'installation_date' => '2026-10-12',
            ],
        );

        $lowSoilReading = SensorReading::query()->firstOrCreate(
            ['client_event_id' => 'seed-reading-haraz-01'],
            [
                'sensor_id' => $sensor1->sensor_id,
                'temperature' => 24.5,
                'air_humidity' => 58.0,
                'soil_humidity' => 24.0,
                'reading_timestamp' => now()->subMinutes(15)->toDateTimeString(),
                'sync_status' => 'synced',
            ],
        );

        SensorReading::query()->firstOrCreate(
            ['client_event_id' => 'seed-reading-haraz-02'],
            [
                'sensor_id' => $sensor2->sensor_id,
                'temperature' => 22.8,
                'air_humidity' => 61.5,
                'soil_humidity' => 48.0,
                'reading_timestamp' => now()->subMinutes(10)->toDateTimeString(),
                'sync_status' => 'synced',
            ],
        );

        SensorReading::query()->firstOrCreate(
            ['client_event_id' => 'seed-reading-ibb-01'],
            [
                'sensor_id' => $sensor3->sensor_id,
                'temperature' => 23.4,
                'air_humidity' => 64.0,
                'soil_humidity' => 52.0,
                'reading_timestamp' => now()->subMinutes(8)->toDateTimeString(),
                'sync_status' => 'synced',
            ],
        );

        AgriculturalRecommendation::query()->firstOrCreate(
            [
                'reading_id' => $lowSoilReading->reading_id,
                'rule_id' => $ruleSoil->rule_id,
            ],
            [
                'recommendation_text' => 'انخفضت رطوبة التربة إلى 24% (أقل من الحد الأدنى 30%). يُنصح بجدولة ري خفيفة لأشجار البن في الحقل الشرقي.',
                'recommended_at' => now()->subMinutes(14)->toDateTimeString(),
            ],
        );

        // 6. منتجات السوق (الأسعار مضبوطة بضرب ×100، والكميات المتاحة مضبوطة بضرب ×1000)
        // تُسند حقول الاعتماد الإدارية صراحةً لأنها خارج $fillable حمايةً من التعديل الجماعي
        $harazCoffee = Product::query()
            ->where('farm_id', $farmHaraz->farm_id)
            ->where('product_name', 'بن حراز الأصيل - درجة أولى')
            ->first();
        if (! $harazCoffee) {
            $harazCoffee = new Product([
                'farm_id' => $farmHaraz->farm_id,
                'product_name' => 'بن حراز الأصيل - درجة أولى',
                'description' => 'بن يمني فاخر مزروع على مدرجات حراز ومجفف طبيعياً على الأسرة المرتفعة.',
                // السعر 4500 سنت = $45.00، والكمية 120000 وحدة مصغرة = 120 كجم
                'price' => 4500,
                'currency' => 'USD',
                'available_quantity' => 120000,
                'unit_of_measure' => 'kg',
                'published_at' => now()->subDays(5)->toDateTimeString(),
                'processing_method' => 'تجفيف طبيعي (Natural)',
                'agricultural_region' => 'حراز - صنعاء',
            ]);
            $harazCoffee->publication_status = 'approved';
            $harazCoffee->moderated_by = $admin?->user_id;
            $harazCoffee->moderated_at = now()->subDays(5)->toDateTimeString();
            $harazCoffee->save();
        }

        $ibbCoffee = Product::query()
            ->where('farm_id', $farmIbb->farm_id)
            ->where('product_name', 'بن إب الدوائري المحمص')
            ->first();
        if (! $ibbCoffee) {
            $ibbCoffee = new Product([
                'farm_id' => $farmIbb->farm_id,
                'product_name' => 'بن إب الدوائري المحمص',
                'description' => 'محصول بن دوائري طازج بنكهة الفواكه المجففة والشوكولاتة.',
                // السعر 3800 سنت = $38.00، والكمية 85000 وحدة مصغرة = 85 كجم
                'price' => 3800,
                'currency' => 'USD',
                'available_quantity' => 85000,
                'unit_of_measure' => 'kg',
                'published_at' => now()->subDays(2)->toDateTimeString(),
                'processing_method' => 'مغسول (Washed)',
                'agricultural_region' => 'بعدان - إب',
            ]);
            $ibbCoffee->publication_status = 'approved';
            $ibbCoffee->moderated_by = $admin?->user_id;
            $ibbCoffee->moderated_at = now()->subDays(2)->toDateTimeString();
            $ibbCoffee->save();
        }

        $qishrProduct = Product::query()
            ->where('farm_id', $farmHaraz->farm_id)
            ->where('product_name', 'قشر بن حرازي عضوي فاخر')
            ->first();
        if (! $qishrProduct) {
            $qishrProduct = new Product([
                'farm_id' => $farmHaraz->farm_id,
                'product_name' => 'قشر بن حرازي عضوي فاخر',
                'description' => 'قشر بن عضوي منتقى بعناية بانتظار مراجعة المشرف للنشر.',
                // السعر 1500 سنت = $15.00، والكمية 60000 وحدة مصغرة = 60 كجم
                'price' => 1500,
                'currency' => 'USD',
                'available_quantity' => 60000,
                'unit_of_measure' => 'kg',
                'processing_method' => 'تجفيف شمسي',
                'agricultural_region' => 'حراز - صنعاء',
            ]);
            $qishrProduct->publication_status = 'pending';
            $qishrProduct->save();
        }

        // 7. Disease Case Logs (for Diagnosis History & Admin Verification)
        DiseaseCaseLog::query()->firstOrCreate(
            ['client_event_id' => 'seed-diagnosis-01'],
            [
                'farm_id' => $farmHaraz->farm_id,
                'disease_id' => $fungalDisease->disease_id,
                'detected_at' => now()->subHours(4)->toDateTimeString(),
                'confidence_score' => 0.94,
                'predicted_label' => 'Fungal_Disease',
                'model_version' => 'coffee_model_adapted_v5',
                'verification_status' => 'pending',
            ],
        );

        DiseaseCaseLog::query()->firstOrCreate(
            ['client_event_id' => 'seed-diagnosis-02'],
            [
                'farm_id' => $farmHaraz->farm_id,
                'disease_id' => null,
                'detected_at' => now()->subDays(2)->toDateTimeString(),
                'confidence_score' => 0.96,
                'predicted_label' => 'Healthy',
                'model_version' => 'coffee_model_adapted_v5',
                'verification_status' => 'verified',
                'verified_by' => $admin?->user_id,
                'verified_at' => now()->subDay()->toDateTimeString(),
            ],
        );

        DiseaseCaseLog::query()->firstOrCreate(
            ['client_event_id' => 'seed-diagnosis-03'],
            [
                'farm_id' => $farmIbb->farm_id,
                'disease_id' => $minerDisease->disease_id,
                'detected_at' => now()->subDays(4)->toDateTimeString(),
                'confidence_score' => 0.89,
                'predicted_label' => 'Miner',
                'model_version' => 'coffee_model_adapted_v5',
                'verification_status' => 'verified',
                'verified_by' => $admin?->user_id,
                'verified_at' => now()->subDays(3)->toDateTimeString(),
            ],
        );

        // 8. Support Tickets
        SupportTicket::query()->firstOrCreate(
            ['user_id' => $farmerUser->user_id, 'issue_type' => 'sensor'],
            [
                'issue_details' => 'استفسار حول معايرة حساس رطوبة التربة في الحقل الشرقي.',
                'ticket_status' => 'open',
            ],
        );
    }
}
