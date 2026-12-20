<?php

namespace Database\Seeders;

use App\Models\SensorType;
use Illuminate\Database\Seeder;

class SensorTypeSeeder extends Seeder
{
    /**
     * Idempotently seeds the supported initial IoT sensor types:
     * 1. DHT22 — Air temperature (°C) and relative air humidity (%)
     * 2. YL-69 — Raw 12-bit ESP32 ADC soil moisture measurement (0-4095 raw ADC;
     *    never interpreted as calibrated volumetric moisture or percentage).
     *
     * Does NOT invent physical fields, hardware installations, or fabricated readings.
     */
    public function run(): void
    {
        $types = [
            [
                'code' => 'DHT22',
                'name_ar' => 'حساس الحرارة ورطوبة الهواء (DHT22)',
                'name_en' => 'DHT22 Temperature & Air Humidity Sensor',
                'default_unit' => '°C / %',
                'measurement_fields' => ['temperature_c', 'air_humidity_percent'],
                'description_ar' => 'يقيس درجة حرارة الهواء (°C) والرطوبة النسبية للهواء (%).',
                'description_en' => 'Measures ambient air temperature (°C) and relative air humidity (%).',
                'is_active' => true,
                'sort_order' => 1,
            ],
            [
                'code' => 'YL-69',
                'name_ar' => 'حساس رطوبة التربة التناظري (YL-69)',
                'name_en' => 'YL-69 Soil Moisture Sensor (Raw ADC)',
                'default_unit' => 'ADC (0-4095)',
                'measurement_fields' => ['soil_moisture_raw_adc'],
                'description_ar' => 'يقيس القيمة التناظرية الخام لمجس التربة عبر محول ADC (0 إلى 4095) دون تحويلها إلى نسبة مئوية.',
                'description_en' => 'Measures raw 12-bit analog-to-digital converter (ADC) soil moisture value (0-4095) without percentage conversion.',
                'is_active' => true,
                'sort_order' => 2,
            ],
        ];

        foreach ($types as $type) {
            SensorType::query()->updateOrCreate(
                ['code' => $type['code']],
                $type,
            );
        }
    }
}
