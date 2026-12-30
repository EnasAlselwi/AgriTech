<?php

namespace Database\Seeders;

use App\Models\AgriculturalRule;
use Illuminate\Database\Seeder;

/**
 * Idempotent AgriTech v1.6 agricultural rules seeder.
 *
 * Scientific validity policy:
 *  - Only rules with approved local validation may be active (`is_active = true`
 *    AND `validation_status = 'approved'`).
 *  - The 3 UCDA reference rules (Uganda, 2019) are seeded INACTIVE pending
 *    local Yemeni validation and (for irrigation) farm-specific soil profile
 *    FC/PWP + multi-point YL-69 VWC calibration.
 *  - No automatic air-humidity rule is seeded because the reviewed sources do
 *    not provide a Yemen-validated RH threshold for the installed sensor and stage.
 *  - Legacy baseline rules from prior seeding are preserved (never deleted so
 *    historical recommendation foreign keys stay intact) and marked inactive /
 *    pending validation.
 */
class AgriculturalRuleSeeder extends Seeder
{
    public function run(): void
    {
        // 1. Mark prior unverified legacy demo rules inactive WITHOUT deleting them.
        $legacyNames = [
            'نطاق درجة الحرارة الملائم لنمو البن' => [
                'validation_status' => 'needs_local_validation',
                'applicability_notes' => 'قاعدة أولية غير موثقة مرجعياً من BaselineDemoDataSeeder القديم (15–28°C). تم إيقافها مع حفظ السجل والتوصيات التاريخية لحين التحقق الزراعي المحلي.',
            ],
            'نطاق الرطوبة الجوية الملائم' => [
                'validation_status' => 'needs_local_validation',
                'applicability_notes' => 'قاعدة أولية غير موثقة مرجعياً من BaselineDemoDataSeeder القديم (40–80%). وفق عقد v1.6 لا توجد عتبة رطوبة جوية معتمدة للبن اليمني في المصادر المراجعة. تم إيقافها مع حفظ السجل والتوصيات التاريخية.',
            ],
            'حدود رطوبة التربة المثلى للبن' => [
                'validation_status' => 'not_implementable_with_current_sensors',
                'applicability_notes' => 'قاعدة أولية غير موثقة (30–70%) ولا تنطبق على قراءات ADC الخام لحساس YL-69 بدون معايرة VWC وملف تربة FC/PWP معتمد. تم إيقافها مع حفظ السجل.',
            ],
        ];

        foreach ($legacyNames as $name => $meta) {
            AgriculturalRule::query()
                ->where('rule_name', $name)
                ->whereNull('rule_code')
                ->update([
                    'is_active' => false,
                    'validation_status' => $meta['validation_status'],
                    'evidence_level' => 'legacy_baseline_unverified',
                    'crop_type' => 'Coffea arabica',
                    'applicability_notes' => $meta['applicability_notes'],
                ]);
        }

        // 2. Upsert the 3 official v1.6 UCDA reference rules (all INACTIVE pending validation).
        $ucdaRules = [
            [
                'rule_code' => 'ARABICA_TEMP_BELOW_15C',
                'rule_name' => 'انخفاض متوسط حرارة الهواء عن المجال الإرشادي للبن العربي',
                'metric_type' => 'temperature',
                'min_threshold' => 15.0,
                'max_threshold' => 15.0,
                'unit' => '°C',
                'severity' => 'warning',
                'condition_type' => 'below_min',
                'operator' => '<',
                'crop_type' => 'Coffea arabica',
                'region_scope' => 'مرجع عام للبن العربي في أوغندا؛ يلزم تحقق محلي في اليمن',
                'growth_stage' => null,
                'validation_status' => 'needs_local_validation',
                'evidence_level' => 'official_extension_handbook',
                'metric_definition' => 'درجة حرارة الهواء اليومية/المتوسط اليومي، وليست قراءة لحظية منفردة.',
                'source_code' => 'UCDA_ARABICA_HANDBOOK_2019',
                'source_title' => 'Arabica Coffee Handbook',
                'source_authors' => 'Uganda Coffee Development Authority',
                'source_year' => 2019,
                'source_url' => 'https://new.ugandacoffee.go.ug/sites/default/files/2022-03/Arabic%20Coffee%20Handbook.pdf',
                'source_page' => 'Chapter 2, section 2.3, printed p.9',
                'applicability_notes' => 'Uganda Arabica extension guidance. It describes mean/daily temperature, not a single instantaneous reading. Reference only pending local Yemeni validation.',
                'aggregation_method' => 'daily_mean',
                'aggregation_window_minutes' => 1440,
                'min_sample_count' => 12,
                'requires_soil_profile' => false,
                'requires_validated_calibration' => false,
                'priority' => 50,
                'recommendation_type' => 'advisory',
                'is_active' => false,
                'recommendation_template_ar' => 'تنبيه للمزارع لمراجعة متوسط الحرارة وظروف الحقل؛ لا يُصدر قرار معالجة آلياً.',
            ],
            [
                'rule_code' => 'ARABICA_TEMP_ABOVE_24C',
                'rule_name' => 'ارتفاع متوسط حرارة الهواء فوق المجال الإرشادي للبن العربي',
                'metric_type' => 'temperature',
                'min_threshold' => 24.0,
                'max_threshold' => 24.0,
                'unit' => '°C',
                'severity' => 'warning',
                'condition_type' => 'above_max',
                'operator' => '>',
                'crop_type' => 'Coffea arabica',
                'region_scope' => 'مرجع عام للبن العربي في أوغندا؛ يلزم تحقق محلي في اليمن',
                'growth_stage' => null,
                'validation_status' => 'needs_local_validation',
                'evidence_level' => 'official_extension_handbook',
                'metric_definition' => 'درجة حرارة الهواء اليومية/المتوسط اليومي، وليست قراءة لحظية منفردة.',
                'source_code' => 'UCDA_ARABICA_HANDBOOK_2019',
                'source_title' => 'Arabica Coffee Handbook',
                'source_authors' => 'Uganda Coffee Development Authority',
                'source_year' => 2019,
                'source_url' => 'https://new.ugandacoffee.go.ug/sites/default/files/2022-03/Arabic%20Coffee%20Handbook.pdf',
                'source_page' => 'Chapter 2, section 2.3, printed p.9',
                'applicability_notes' => 'Uganda Arabica extension guidance. It describes mean/daily temperature, not a single instantaneous reading. Reference only pending local Yemeni validation.',
                'aggregation_method' => 'daily_mean',
                'aggregation_window_minutes' => 1440,
                'min_sample_count' => 12,
                'requires_soil_profile' => false,
                'requires_validated_calibration' => false,
                'priority' => 50,
                'recommendation_type' => 'advisory',
                'is_active' => false,
                'recommendation_template_ar' => 'تنبيه للمزارع لمراجعة متوسط الحرارة والظل وتوفر الماء؛ لا يُصدر قرار ري آلياً.',
            ],
            [
                'rule_code' => 'ARABICA_IRRIGATION_50_MAD',
                'rule_name' => 'توقيت تقييم الري عند استنزاف 50 بالمئة من الماء المتاح',
                'metric_type' => 'soil_moisture_depletion_percent',
                'min_threshold' => 50.0,
                'max_threshold' => 50.0,
                'unit' => '%',
                'severity' => 'warning',
                'condition_type' => 'above_max',
                'operator' => '>=',
                'crop_type' => 'Coffea arabica',
                'region_scope' => 'مرجع إرشادي عام؛ يتطلب تحققاً ومعايرة لتربة ومزارع اليمن',
                'growth_stage' => null,
                'validation_status' => 'not_implementable_with_current_sensors',
                'evidence_level' => 'official_extension_handbook',
                'metric_definition' => 'نسبة استنزاف الماء المتاح = (FC - المحتوى المائي الحالي) / (FC - PWP) × 100؛ تتطلب FC وPWP ومحتوى مائي حجمي موثوق.',
                'source_code' => 'UCDA_ARABICA_HANDBOOK_2019',
                'source_title' => 'Arabica Coffee Handbook',
                'source_authors' => 'Uganda Coffee Development Authority',
                'source_year' => 2019,
                'source_url' => 'https://new.ugandacoffee.go.ug/sites/default/files/2022-03/Arabic%20Coffee%20Handbook.pdf',
                'source_page' => 'Chapter 3, section 3.11.4, printed p.28',
                'applicability_notes' => 'Rule-of-thumb irrigation timing when 50% of available soil moisture is depleted. Requires local FC/PWP and calibrated VWC; not derivable from YL-69 two-point dry/wet index.',
                'aggregation_method' => 'latest_valid',
                'aggregation_window_minutes' => null,
                'min_sample_count' => 1,
                'requires_soil_profile' => true,
                'requires_validated_calibration' => true,
                'priority' => 40,
                'recommendation_type' => 'irrigation_assessment',
                'is_active' => false,
                'recommendation_template_ar' => 'إجراء تقييم ميداني لحاجة النبات إلى الري، مع مراعاة المطر ومرحلة نمو البن وحالة المزرعة.',
            ],
        ];

        foreach ($ucdaRules as $rule) {
            AgriculturalRule::query()->updateOrCreate(
                ['rule_code' => $rule['rule_code']],
                $rule,
            );
        }
    }
}
