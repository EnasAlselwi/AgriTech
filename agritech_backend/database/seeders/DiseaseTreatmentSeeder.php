<?php

namespace Database\Seeders;

use App\Models\AgriculturalReference;
use App\Models\Disease;
use App\Models\Treatment;
use Illuminate\Database\Seeder;

class DiseaseTreatmentSeeder extends Seeder
{
    /**
     * Idempotently seed the verified coffee leaf disease, treatment, and
     * reference records already defined in BaselineDemoDataSeeder without
     * modifying any demo users, farms, fields, devices, products, or orders.
     */
    public function run(): void
    {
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
    }
}
