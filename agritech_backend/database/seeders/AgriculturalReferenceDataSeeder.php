<?php

namespace Database\Seeders;

use App\Models\AgriculturalReferenceData;
use App\Models\AgriculturalSource;
use App\Models\SensorMeasurementSpec;
use Illuminate\Database\Seeder;

/**
 * Idempotent AgriTech v1.6 seeder for:
 *  - 6 verified agricultural_sources
 *  - 4 sensor_measurement_specs (hardware limits, NOT crop thresholds)
 *  - 14 summary agricultural_reference_data records
 *  - 156 detailed Yemen JAST 2024 plantation x cultivar observations (12 x 13)
 *
 * Published observations are kept strictly separate from executable rules.
 */
class AgriculturalReferenceDataSeeder extends Seeder
{
    public function run(): void
    {
        $this->seedSources();
        $this->seedSensorSpecs();
        $this->seedSummaryReferenceData();
        $this->seedDetailedJast2024Observations();
    }

    private function seedSources(): void
    {
        $sources = [
            [
                'source_code' => 'YE_JAST_COFFEE_SOIL_2024',
                'source_title' => 'Soil Characters of the Four Main Coffea arabica L. Cultivars in Yemen',
                'authors' => 'H. M. Ibrahim; F. A. Alhadi; S. A. A. Alhaidrai',
                'publication_year' => 2024,
                'publisher_or_journal' => 'Sana’a University Journal of Applied Sciences and Technology',
                'volume_issue_pages' => 'Vol. 2, No. 3, pp. 241–253',
                'doi' => '10.59628/jast.v2i3.1065',
                'source_url' => 'https://journals.su.edu.ye/index.php/jast/en/article/download/1065/491',
                'source_type' => 'peer_reviewed_research',
                'geographic_scope' => 'Yemen: Haraz (Sana’a), Hufash (Al-Mahweet), Qafr (Ibb)',
                'notes' => '12 plantations; four cultivars; five field subsamples mixed per plantation; sampled March–April 2022 at 0–20 cm.',
            ],
            [
                'source_code' => 'UCDA_ARABICA_HANDBOOK_2019',
                'source_title' => 'Arabica Coffee Handbook',
                'authors' => 'Uganda Coffee Development Authority',
                'publication_year' => 2019,
                'publisher_or_journal' => 'Uganda Coffee Development Authority',
                'volume_issue_pages' => 'Chapter 2 p.9; Chapter 3 section 3.11.4 p.28',
                'doi' => null,
                'source_url' => 'https://new.ugandacoffee.go.ug/sites/default/files/2022-03/Arabic%20Coffee%20Handbook.pdf',
                'source_type' => 'official_extension_handbook',
                'geographic_scope' => 'Uganda; general Coffea arabica guidance',
                'notes' => 'Reference guidance only; not a Yemen-specific validation.',
            ],
            [
                'source_code' => 'ADLA_SENSORS_2020',
                'source_title' => 'Laboratory Calibration and Performance Evaluation of Low-Cost Capacitive and Very Low-Cost Resistive Soil Moisture Sensors',
                'authors' => 'Soham Adla; Neeraj Kumar Rai; Sri Harsha Karumanchi; Shivam Tripathi; Markus Disse; Saket Pande',
                'publication_year' => 2020,
                'publisher_or_journal' => 'Sensors',
                'volume_issue_pages' => '20(2), 363',
                'doi' => '10.3390/s20020363',
                'source_url' => 'https://www.mdpi.com/1424-8220/20/2/363',
                'source_type' => 'peer_reviewed_research',
                'geographic_scope' => 'Laboratory soil-specific calibration study',
                'notes' => 'YL69 resistive output is affected by soil ion concentration; calibration and recalibration are required.',
            ],
            [
                'source_code' => 'AOSONG_AM2302_MANUAL',
                'source_title' => 'AM2302 Technical Manual (DHT22)',
                'authors' => 'Guangzhou Aosong Electronics Co., Ltd.',
                'publication_year' => 2025,
                'publisher_or_journal' => 'Aosong Electronics',
                'volume_issue_pages' => 'Version 1.0, pp. 2–3',
                'doi' => null,
                'source_url' => 'https://aosong.com/uploadfiles/2025/04/20250417105409216.pdf',
                'source_type' => 'manufacturer_datasheet',
                'geographic_scope' => 'DHT22 / AM2302 hardware specification',
                'notes' => 'Hardware measurement limits only; not crop suitability thresholds.',
            ],
            [
                'source_code' => 'ESPRESSIF_ARDUINO_ADC',
                'source_title' => 'Arduino-ESP32 ADC API Documentation',
                'authors' => 'Espressif Systems',
                'publication_year' => null,
                'publisher_or_journal' => 'Espressif Documentation',
                'volume_issue_pages' => null,
                'doi' => null,
                'source_url' => 'https://docs.espressif.com/projects/arduino-esp32/en/latest/api/adc.html',
                'source_type' => 'manufacturer_technical_documentation',
                'geographic_scope' => 'ESP32 ADC',
                'notes' => 'Default analogRead resolution is 12-bit (0–4095) in the documented Arduino-ESP32 context; configure/read actual board and attenuation.',
            ],
            [
                'source_code' => 'USDA_NRCS_SOIL_WATER_2014',
                'source_title' => 'Soil Survey Field and Laboratory Methods Manual, Soil Survey Investigations Report No. 51, Version 2',
                'authors' => 'Soil Survey Staff, USDA-NRCS',
                'publication_year' => 2014,
                'publisher_or_journal' => 'USDA Natural Resources Conservation Service',
                'volume_issue_pages' => 'Water retention / pressure plate and pressure membrane methods',
                'doi' => null,
                'source_url' => 'https://www.nrcs.usda.gov/sites/default/files/2023-01/SSIR51.pdf',
                'source_type' => 'official_soil_laboratory_manual',
                'geographic_scope' => 'Soil laboratory methods',
                'notes' => 'Use laboratory-measured water retention parameters; selection of FC pressure depends on soil texture and method.',
            ],
        ];

        foreach ($sources as $source) {
            AgriculturalSource::query()->updateOrCreate(
                ['source_code' => $source['source_code']],
                $source,
            );
        }
    }

    private function seedSensorSpecs(): void
    {
        $specs = [
            [
                'hardware_model' => 'DHT22 / AM2302',
                'metric_type' => 'temperature',
                'minimum_value' => -40,
                'maximum_value' => 80,
                'unit' => '°C',
                'typical_accuracy' => '±0.5 °C typical',
                'maximum_accuracy' => 'See manufacturer curve; up to approx. ±2 °C at range extremes',
                'resolution' => '0.1 °C',
                'minimum_sampling_interval_seconds' => 2,
                'source_code' => 'AOSONG_AM2302_MANUAL',
                'applicability_notes' => 'Hardware operating/measuring range; do not treat as agronomic optimum.',
            ],
            [
                'hardware_model' => 'DHT22 / AM2302',
                'metric_type' => 'air_humidity',
                'minimum_value' => 0,
                'maximum_value' => 99.9,
                'unit' => '%RH',
                'typical_accuracy' => '±2 %RH typical at 25°C',
                'maximum_accuracy' => 'See manufacturer curve; up to approx. ±5 %RH at range extremes',
                'resolution' => '0.1 %RH',
                'minimum_sampling_interval_seconds' => 2,
                'source_code' => 'AOSONG_AM2302_MANUAL',
                'applicability_notes' => 'Manufacturer notes stable recommended working scope is 0–80 %RH; above this may cause temporary drift.',
            ],
            [
                'hardware_model' => 'ESP32 ADC1 12-bit',
                'metric_type' => 'soil_moisture_raw',
                'minimum_value' => 0,
                'maximum_value' => 4095,
                'unit' => 'ADC_count',
                'typical_accuracy' => null,
                'maximum_accuracy' => null,
                'resolution' => '12-bit',
                'minimum_sampling_interval_seconds' => null,
                'source_code' => 'ESPRESSIF_ARDUINO_ADC',
                'applicability_notes' => 'This is the ESP32 ADC representation, not a universal YL-69 moisture range. ADC attenuation and board must be configured and documented.',
            ],
            [
                'hardware_model' => 'YL-69',
                'metric_type' => 'soil_moisture_vwc',
                'minimum_value' => null,
                'maximum_value' => null,
                'unit' => 'm3/m3',
                'typical_accuracy' => null,
                'maximum_accuracy' => null,
                'resolution' => null,
                'minimum_sampling_interval_seconds' => null,
                'source_code' => 'ADLA_SENSORS_2020',
                'applicability_notes' => 'No universal accuracy or raw-to-VWC conversion is specified. Requires multi-point soil-specific calibration.',
            ],
        ];

        foreach ($specs as $spec) {
            SensorMeasurementSpec::query()->updateOrCreate(
                [
                    'hardware_model' => $spec['hardware_model'],
                    'metric_type' => $spec['metric_type'],
                ],
                $spec,
            );
        }
    }

    private function seedSummaryReferenceData(): void
    {
        $jastBase = [
            'source_code' => 'YE_JAST_COFFEE_SOIL_2024',
            'source_title' => 'Soil Characters of the Four Main Coffea arabica L. Cultivars in Yemen',
            'source_authors' => 'H. M. Ibrahim; F. A. Alhadi; S. A. A. Alhaidrai',
            'publication_year' => 2024,
            'doi' => '10.59628/jast.v2i3.1065',
            'source_url' => 'https://journals.su.edu.ye/index.php/jast/article/download/1065/491',
            'crop_type' => 'Coffea arabica',
            'cultivar' => null,
            'country' => 'Yemen',
            'governorate' => 'صنعاء؛ المحويت؛ إب',
            'district' => 'حراز؛ حفاش؛ القفر',
            'sample_count' => 12,
            'sample_period' => 'مارس 2022 إلى أبريل 2022',
            'data_class' => 'observed_study_range',
            'sample_depth_cm' => 20,
            'sample_method' => 'Soil samples air-dried, sieved through 2 mm; physical sieve analysis and specified chemical laboratory methods.',
            'sample_design' => '12 plantations across Haraz (Sana’a), Hufash (Al-Mahweet), and Qafr (Ibb); five field subsamples composited per plantation; March–April 2022.',
        ];

        $ucdaBase = [
            'source_code' => 'UCDA_ARABICA_HANDBOOK_2019',
            'source_title' => 'Arabica Coffee Handbook',
            'source_authors' => 'Uganda Coffee Development Authority',
            'publication_year' => 2019,
            'doi' => null,
            'source_url' => 'https://new.ugandacoffee.go.ug/sites/default/files/2022-03/Arabic%20Coffee%20Handbook.pdf',
            'crop_type' => 'Coffea arabica',
            'cultivar' => null,
            'country' => 'Uganda',
            'governorate' => null,
            'district' => null,
            'sample_count' => null,
            'sample_period' => null,
            'data_class' => 'published_guideline',
        ];

        $rows = [
            $jastBase + ['ref_key' => 'sum:jast:soil_texture', 'source_page' => 'pp. 241-247; Table 3', 'metric_code' => 'soil_texture', 'metric_name' => 'قوام التربة', 'min_value' => null, 'max_value' => null, 'value_text' => 'Sandy loam إلى Loamy sand', 'unit' => null, 'interpretation_note' => 'وصف نطاق قوام التربة للأصناف الأربعة في 12 مزرعة؛ ليس تصنيفاً لكل مزارع اليمن.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_ph', 'source_page' => 'pp. 241-247; Table 3', 'metric_code' => 'soil_ph', 'metric_name' => 'الرقم الهيدروجيني للتربة pH', 'min_value' => 7.08, 'max_value' => 8.28, 'value_text' => null, 'unit' => 'pH', 'interpretation_note' => 'مدى نتائج العينات المنشورة، وليس حداً مثالياً أو قاعدة تسميد/معالجة.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_nitrogen', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_nitrogen', 'metric_name' => 'النيتروجين في التربة', 'min_value' => 3.2, 'max_value' => 4.9, 'value_text' => null, 'unit' => '%', 'interpretation_note' => 'قيم الدراسة كما وردت في الجدول؛ لا تُستخدم لتحديد جرعة سماد دون تحليل تربة وتفسير مختص.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_calcium_carbonate', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_calcium_carbonate', 'metric_name' => 'كربونات الكالسيوم CaCO3', 'min_value' => 10, 'max_value' => 16, 'value_text' => null, 'unit' => '%', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل هدفاً زراعياً أو حداً تشغيلياً.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_sodium', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_sodium', 'metric_name' => 'الصوديوم Na', 'min_value' => 10, 'max_value' => 80, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل مستوى مستهدفاً.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_potassium', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_potassium', 'metric_name' => 'البوتاسيوم K', 'min_value' => 4, 'max_value' => 6, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يُستخدم كحد نقص/كفاية دون تفسير التحليل وطريقة الاستخلاص.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_phosphorus', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_phosphorus', 'metric_name' => 'الفوسفور P', 'min_value' => 21.3, 'max_value' => 33, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل جرعة سماد أو حد كفاية.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_iron', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_iron', 'metric_name' => 'الحديد Fe', 'min_value' => 10.4, 'max_value' => 19.2, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل مستوى مستهدفاً.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_manganese', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_manganese', 'metric_name' => 'المنغنيز Mn', 'min_value' => 0.64, 'max_value' => 1.93, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل مستوى مستهدفاً.'],
            $jastBase + ['ref_key' => 'sum:jast:soil_zinc', 'source_page' => 'pp. 246-247; Table 3', 'metric_code' => 'soil_zinc', 'metric_name' => 'الزنك Zn', 'min_value' => 0.83, 'max_value' => 2.78, 'value_text' => null, 'unit' => 'ppm', 'interpretation_note' => 'مدى منشور في عينات الدراسة؛ لا يمثل مستوى مستهدفاً.'],
            $ucdaBase + ['ref_key' => 'sum:ucda:temp', 'source_page' => 'الفصل 2، القسم 2.3، الصفحة المطبوعة 9', 'metric_code' => 'arabica_temperature_reference', 'metric_name' => 'المجال الحراري اليومي الإرشادي للبن العربي', 'min_value' => 15, 'max_value' => 24, 'value_text' => null, 'unit' => '°C', 'interpretation_note' => 'مرجع إرشادي صادر في سياق أوغندا؛ لا يُعامل كحد محلي معتمد لليمن دون تحقق.'],
            $ucdaBase + ['ref_key' => 'sum:ucda:rain', 'source_page' => 'الفصل 2، القسم 2.4، الصفحة المطبوعة 9', 'metric_code' => 'arabica_annual_rainfall_reference', 'metric_name' => 'الأمطار السنوية الإرشادية للبن العربي', 'min_value' => 1200, 'max_value' => 1800, 'value_text' => null, 'unit' => 'mm/year', 'interpretation_note' => 'يتطلب توزيعاً مناسباً خلال السنة؛ مرجع أوغندي وليس قياساً للمناطق اليمنية.'],
            $ucdaBase + ['ref_key' => 'sum:ucda:mad', 'source_page' => 'الفصل 3، القسم 3.11.4، الصفحة المطبوعة 28', 'metric_code' => 'irrigation_available_moisture_depletion', 'metric_name' => 'استنزاف الماء المتاح عند توقيت الري', 'min_value' => 50, 'max_value' => 50, 'value_text' => null, 'unit' => '%', 'interpretation_note' => 'قاعدة إرشادية عامة لتوقيت الري؛ يلزم قياس FC وPWP والمحتوى المائي الحالي قبل حسابها.'],
            [
                'ref_key' => 'sum:adla:yl69',
                'source_code' => 'ADLA_SENSORS_2020',
                'source_title' => 'Laboratory Calibration and Performance Evaluation of Low-Cost Capacitive and Very Low-Cost Resistive Soil Moisture Sensors',
                'source_authors' => 'Soham Adla et al.',
                'publication_year' => 2020,
                'doi' => '10.3390/s20020363',
                'source_url' => 'https://www.mdpi.com/1424-8220/20/2/363',
                'source_page' => 'القسم 2.1.2 والملخص',
                'crop_type' => 'Coffea arabica',
                'cultivar' => null,
                'country' => null,
                'governorate' => null,
                'district' => null,
                'metric_code' => 'yl69_calibration_requirement',
                'metric_name' => 'ضرورة معايرة حساس YL-69 بحسب التربة',
                'min_value' => null,
                'max_value' => null,
                'value_text' => 'YL69 حساس مقاومي منخفض التكلفة؛ تتأثر قراءته بخصائص التربة والملوحة، ويلزم تطوير معايرة خاصة بالتربة وإعادة معايرة دورية.',
                'unit' => 'نص مرجعي',
                'sample_count' => null,
                'sample_period' => null,
                'data_class' => 'published_methodological_evidence',
                'interpretation_note' => 'لا توجد عتبة ADC عامة صالحة لكل تربة. لا تحول القراءة الخام إلى VWC دون معايرة مناسبة.',
            ],
        ];

        foreach ($rows as $row) {
            AgriculturalReferenceData::query()->updateOrCreate(
                ['ref_key' => $row['ref_key']],
                $row,
            );
        }
    }

    private function seedDetailedJast2024Observations(): void
    {
        $metricsMeta = [
            'silt_percent' => ['Silt fraction', '%', 'Table 2', 'Particle-size sieve analysis and soil textural triangle'],
            'clay_percent' => ['Clay fraction', '%', 'Table 2', 'Particle-size sieve analysis and soil textural triangle'],
            'sand_percent' => ['Sand fraction', '%', 'Table 2', 'Particle-size sieve analysis and soil textural triangle'],
            'soil_texture' => ['Soil texture', null, 'Table 2', 'Particle-size sieve analysis and soil textural triangle'],
            'soil_ph' => ['Soil pH', 'pH', 'Table 3', 'Soil pH: 1:5 W/V extract and glass electrode'],
            'soil_nitrogen' => ['Available nitrogen', '%', 'Table 3', 'Available nitrogen: alkaline permanganate method'],
            'soil_caco3' => ['Calcium carbonate (CaCO3)', '%', 'Table 3', 'Calcium carbonate: Jackson titration method'],
            'soil_sodium' => ['Available sodium (Na)', 'ppm', 'Table 3', 'Available sodium: 1:5 W/V extract and flame photometer'],
            'soil_potassium' => ['Available potassium (K)', 'ppm', 'Table 3', 'Available potassium: ammonium acetate extraction and flame photometer'],
            'soil_phosphorus' => ['Available phosphorus (P)', 'ppm', 'Table 3', 'Available phosphorus: Olsen method'],
            'soil_iron' => ['Available iron (Fe)', 'ppm', 'Table 3', 'Available Fe, Mn, Zn: DTPA extraction and atomic absorption spectrophotometer'],
            'soil_manganese' => ['Available manganese (Mn)', 'ppm', 'Table 3', 'Available Fe, Mn, Zn: DTPA extraction and atomic absorption spectrophotometer'],
            'soil_zinc' => ['Available zinc (Zn)', 'ppm', 'Table 3', 'Available Fe, Mn, Zn: DTPA extraction and atomic absorption spectrophotometer'],
        ];

        $plantations = [
            ['Sana’a', 'Haraz', 'Bura’ai', 15.0208667, 43.7578222, 2094, ['silt_percent' => 25, 'clay_percent' => 15, 'sand_percent' => 60, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.12, 'soil_nitrogen' => 3.3, 'soil_caco3' => 15, 'soil_sodium' => 10, 'soil_potassium' => 5, 'soil_phosphorus' => 29, 'soil_iron' => 15.7, 'soil_manganese' => 1.0, 'soil_zinc' => 0.91]],
            ['Sana’a', 'Haraz', 'Dawairi', 15.0224333, 43.7538528, 2213, ['silt_percent' => 35, 'clay_percent' => 8, 'sand_percent' => 57, 'soil_texture' => 'Sandy loam', 'soil_ph' => 7.08, 'soil_nitrogen' => 3.2, 'soil_caco3' => 13, 'soil_sodium' => 30, 'soil_potassium' => 4, 'soil_phosphorus' => 26, 'soil_iron' => 14.7, 'soil_manganese' => 1.0, 'soil_zinc' => 2.0]],
            ['Sana’a', 'Haraz', 'Tufahi', 15.0228833, 43.7515917, 2324, ['silt_percent' => 17, 'clay_percent' => 10, 'sand_percent' => 73, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.05, 'soil_nitrogen' => 3.7, 'soil_caco3' => 11, 'soil_sodium' => 50, 'soil_potassium' => 5, 'soil_phosphorus' => 25, 'soil_iron' => 19.2, 'soil_manganese' => 1.45, 'soil_zinc' => 1.72]],
            ['Sana’a', 'Haraz', 'Udaini', 15.0227194, 43.7498917, 2380, ['silt_percent' => 21, 'clay_percent' => 8, 'sand_percent' => 71, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.08, 'soil_nitrogen' => 4.5, 'soil_caco3' => 14, 'soil_sodium' => 70, 'soil_potassium' => 5, 'soil_phosphorus' => 26, 'soil_iron' => 10.4, 'soil_manganese' => 0.73, 'soil_zinc' => 2.75]],
            ['Al-Mahweet', 'Hufash', 'Bura’ai', 15.3703583, 43.3651972, 2183, ['silt_percent' => 14, 'clay_percent' => 11, 'sand_percent' => 75, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.24, 'soil_nitrogen' => 3.8, 'soil_caco3' => 10, 'soil_sodium' => 30, 'soil_potassium' => 5, 'soil_phosphorus' => 27, 'soil_iron' => 11.1, 'soil_manganese' => 1.63, 'soil_zinc' => 0.83]],
            ['Al-Mahweet', 'Hufash', 'Dawairi', 15.3711417, 43.3645917, 2280, ['silt_percent' => 19, 'clay_percent' => 12, 'sand_percent' => 69, 'soil_texture' => 'Sandy loam', 'soil_ph' => 7.83, 'soil_nitrogen' => 4.7, 'soil_caco3' => 15, 'soil_sodium' => 40, 'soil_potassium' => 5, 'soil_phosphorus' => 21.3, 'soil_iron' => 10.7, 'soil_manganese' => 0.67, 'soil_zinc' => 2.52]],
            ['Al-Mahweet', 'Hufash', 'Tufahi', 15.3711111, 43.3653972, 2230, ['silt_percent' => 4, 'clay_percent' => 2, 'sand_percent' => 94, 'soil_texture' => 'Sand', 'soil_ph' => 8.11, 'soil_nitrogen' => 3.6, 'soil_caco3' => 14, 'soil_sodium' => 80, 'soil_potassium' => 5, 'soil_phosphorus' => 23.8, 'soil_iron' => 11.6, 'soil_manganese' => 1.04, 'soil_zinc' => 2.53]],
            ['Al-Mahweet', 'Hufash', 'Udaini', 15.3721583, 43.3639167, 2312, ['silt_percent' => 8, 'clay_percent' => 5, 'sand_percent' => 87, 'soil_texture' => 'Sandy loam', 'soil_ph' => 7.96, 'soil_nitrogen' => 4.2, 'soil_caco3' => 15, 'soil_sodium' => 30, 'soil_potassium' => 6, 'soil_phosphorus' => 33, 'soil_iron' => 16.2, 'soil_manganese' => 1.12, 'soil_zinc' => 1.79]],
            ['Ibb', 'Qafr', 'Bura’ai', 14.3079194, 44.0770389, 1247, ['silt_percent' => 17, 'clay_percent' => 5, 'sand_percent' => 78, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.1, 'soil_nitrogen' => 3.4, 'soil_caco3' => 15, 'soil_sodium' => 20, 'soil_potassium' => 5, 'soil_phosphorus' => 28, 'soil_iron' => 11.3, 'soil_manganese' => 0.93, 'soil_zinc' => 1.87]],
            ['Ibb', 'Qafr', 'Dawairi', 14.30945, 44.0777889, 1248, ['silt_percent' => 25, 'clay_percent' => 9, 'sand_percent' => 66, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.06, 'soil_nitrogen' => 4.6, 'soil_caco3' => 14, 'soil_sodium' => 30, 'soil_potassium' => 5, 'soil_phosphorus' => 30, 'soil_iron' => 13.6, 'soil_manganese' => 1.93, 'soil_zinc' => 1.67]],
            ['Ibb', 'Qafr', 'Tufahi', 14.3066694, 44.0764833, 1247, ['silt_percent' => 7, 'clay_percent' => 4, 'sand_percent' => 89, 'soil_texture' => 'Sand', 'soil_ph' => 8.28, 'soil_nitrogen' => 4.4, 'soil_caco3' => 15, 'soil_sodium' => 30, 'soil_potassium' => 5, 'soil_phosphorus' => 17, 'soil_iron' => 12.1, 'soil_manganese' => 1.33, 'soil_zinc' => 1.56]],
            ['Ibb', 'Qafr', 'Udaini', 14.3106556, 44.0784889, 1260, ['silt_percent' => 19, 'clay_percent' => 9, 'sand_percent' => 72, 'soil_texture' => 'Sandy loam', 'soil_ph' => 8.04, 'soil_nitrogen' => 4.9, 'soil_caco3' => 16, 'soil_sodium' => 20, 'soil_potassium' => 5, 'soil_phosphorus' => 23, 'soil_iron' => 17.2, 'soil_manganese' => 0.64, 'soil_zinc' => 2.78]],
        ];

        $note = 'One plantation composite sample made by mixing five subsamples selected from about 60 sites across 12 plantations; sampling depth 0–20 cm; March–April 2022. Published observation, not an agronomic optimum or universal threshold.';

        foreach ($plantations as [$gov, $dist, $cultivar, $lat, $lon, $alt, $values]) {
            foreach ($values as $code => $val) {
                [$name, $unit, $page, $method] = $metricsMeta[$code];
                $isText = is_string($val);
                $slug = strtolower(preg_replace('/[^a-zA-Z0-9]+/', '_', "{$dist}_{$cultivar}_{$code}") ?? $code);

                AgriculturalReferenceData::query()->updateOrCreate(
                    ['ref_key' => "jast2024:{$slug}"],
                    [
                        'source_code' => 'YE_JAST_COFFEE_SOIL_2024',
                        'source_title' => 'Soil Characters of the Four Main Coffea arabica L. Cultivars in Yemen',
                        'source_authors' => 'H. M. Ibrahim; F. A. Alhadi; S. A. A. Alhaidrai',
                        'publication_year' => 2024,
                        'doi' => '10.59628/jast.v2i3.1065',
                        'source_url' => 'https://journals.su.edu.ye/index.php/jast/en/article/download/1065/491',
                        'source_page' => $page,
                        'crop_type' => 'Coffea arabica',
                        'cultivar' => $cultivar,
                        'country' => 'Yemen',
                        'governorate' => $gov,
                        'district' => $dist,
                        'metric_code' => $code,
                        'metric_name' => $name,
                        'min_value' => $isText ? null : (float) $val,
                        'max_value' => $isText ? null : (float) $val,
                        'value_text' => $isText ? $val : null,
                        'unit' => $unit,
                        'sample_count' => 5,
                        'sample_period' => 'March–April 2022',
                        'data_class' => 'published_location_observation',
                        'interpretation_note' => $note,
                        'location_latitude' => $lat,
                        'location_longitude' => $lon,
                        'altitude_m' => $alt,
                        'sample_depth_cm' => 20,
                        'sample_method' => $method,
                        'sample_design' => '5 subsamples composited into one plantation sample',
                    ],
                );
            }
        }
    }
}
