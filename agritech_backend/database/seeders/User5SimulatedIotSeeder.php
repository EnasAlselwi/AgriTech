<?php

namespace Database\Seeders;

use App\Models\AgriculturalRule;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Field;
use App\Models\Sensor;
use App\Models\User;
use App\Services\SensorReadingService;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

class User5SimulatedIotSeeder extends Seeder
{
    public function run(): void
    {
        $user = User::query()->with('farmer')->find(5);
        if (! $user || ! $user->farmer) {
            return;
        }

        // Ensure all 3 optimal-range coffee rules use outside_range
        AgriculturalRule::query()
            ->whereIn('metric_type', ['soil_humidity', 'temperature', 'air_humidity'])
            ->update(['condition_type' => 'outside_range', 'is_active' => true]);

        $farmer = $user->farmer;
        $farm = Farm::query()
            ->where('farmer_id', $farmer->farmer_id)
            ->orderBy('farm_id')
            ->first();

        if (! $farm) {
            $farm = Farm::query()->create([
                'farmer_id' => $farmer->farmer_id,
                'farm_name' => 'مزرعة الياس النموذجية',
                'governorate' => 'إب',
                'district' => 'دار الشرف',
            ]);
        }

        $fieldNorth = Field::query()->firstOrCreate(
            ['farm_id' => $farm->farm_id, 'field_name' => 'حقل المدرج الشمالي'],
            ['area_value' => 1.8, 'area_unit' => 'hectare', 'crop_type' => 'بن حرازي', 'notes' => 'حقل محاكاة IoT الرئيسي']
        );

        $fieldSouth = Field::query()->firstOrCreate(
            ['farm_id' => $farm->farm_id, 'field_name' => 'حقل المدرج الجنوبي'],
            ['area_value' => 1.2, 'area_unit' => 'hectare', 'crop_type' => 'بن خولاني', 'notes' => 'حقل محاكاة IoT الجنوبي']
        );

        $deviceMain = Esp32Device::query()->updateOrCreate(
            ['device_code' => 'ESP32-USER5-01'],
            [
                'device_name' => 'محطة استشعار مزرعة الياس الرئيسية',
                'status' => 'active',
                'last_seen_at' => Carbon::now(),
            ]
        );

        $deviceSouth = Esp32Device::query()->updateOrCreate(
            ['device_code' => 'ESP32-USER5-02'],
            [
                'device_name' => 'محطة المدرج الجنوبي',
                'status' => 'active',
                'last_seen_at' => Carbon::now()->subMinutes(8),
            ]
        );

        $soilSensor = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-U5-SOIL-01'],
            [
                'field_id' => $fieldNorth->field_id,
                'device_id' => $deviceMain->device_id,
                'sensor_type' => 'soil',
                'description' => 'حساس رطوبة التربة - المدرج الشمالي',
                'unit_of_measure' => '%',
                'status' => 'active',
                'installation_date' => Carbon::now()->subDays(30)->toDateString(),
            ]
        );

        $tempSensor = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-U5-TEMP-01'],
            [
                'field_id' => $fieldNorth->field_id,
                'device_id' => $deviceMain->device_id,
                'sensor_type' => 'temperature',
                'description' => 'حساس حرارة الجو - المدرج الشمالي',
                'unit_of_measure' => '°C',
                'status' => 'active',
                'installation_date' => Carbon::now()->subDays(30)->toDateString(),
            ]
        );

        $airSensor = Sensor::query()->firstOrCreate(
            ['serial_number' => 'SNS-U5-AIR-01'],
            [
                'field_id' => $fieldSouth->field_id,
                'device_id' => $deviceSouth->device_id,
                'sensor_type' => 'humidity',
                'description' => 'حساس الرطوبة الجوية - المدرج الجنوبي',
                'unit_of_measure' => '%',
                'status' => 'active',
                'installation_date' => Carbon::now()->subDays(30)->toDateString(),
            ]
        );

        /** @var SensorReadingService $readingService */
        $readingService = app(SensorReadingService::class);
        $now = Carbon::now();

        // 1) Daily historical points for days 2..29 ago (for 7d & 30d charts)
        for ($day = 29; $day >= 2; $day--) {
            $ts = $now->copy()->subDays($day)->setTime(12, 0)->toDateTimeString();
            $wave = sin($day * 0.45);

            $readingService->ingestForSensor($soilSensor, [
                'client_event_id' => "u5-soil-d{$day}",
                'soil_humidity' => round(48.0 + ($wave * 10.0), 1),
                'reading_timestamp' => $ts,
            ]);

            $readingService->ingestForSensor($tempSensor, [
                'client_event_id' => "u5-temp-d{$day}",
                'temperature' => round(22.5 + ($wave * 3.0), 1),
                'reading_timestamp' => $ts,
            ]);

            $readingService->ingestForSensor($airSensor, [
                'client_event_id' => "u5-air-d{$day}",
                'air_humidity' => round(60.0 + ($wave * 8.0), 1),
                'reading_timestamp' => $ts,
            ]);
        }

        // 2) Hourly points over the last 24 hours (for 24h chart)
        for ($hour = 24; $hour >= 1; $hour -= 3) {
            $ts = $now->copy()->subHours($hour)->toDateTimeString();
            $wave = cos($hour * 0.4);

            $readingService->ingestForSensor($soilSensor, [
                'client_event_id' => "u5-soil-h{$hour}",
                'soil_humidity' => round(38.0 + ($wave * 6.0), 1),
                'reading_timestamp' => $ts,
            ]);

            $readingService->ingestForSensor($tempSensor, [
                'client_event_id' => "u5-temp-h{$hour}",
                'temperature' => round(24.0 + ($wave * 3.2), 1),
                'reading_timestamp' => $ts,
            ]);

            $readingService->ingestForSensor($airSensor, [
                'client_event_id' => "u5-air-h{$hour}",
                'air_humidity' => round(58.0 - ($wave * 7.0), 1),
                'reading_timestamp' => $ts,
            ]);
        }

        // 3) Latest readings right now (including alert-triggering soil & temp values!)
        $readingService->ingestForSensor($soilSensor, [
            'client_event_id' => 'u5-soil-latest',
            'soil_humidity' => 23.5, // Below 30% -> triggers soil alert + recommendation + notification
            'reading_timestamp' => $now->copy()->subMinutes(5)->toDateTimeString(),
        ]);

        $readingService->ingestForSensor($tempSensor, [
            'client_event_id' => 'u5-temp-latest',
            'temperature' => 29.4, // Above 28°C -> triggers heat alert + recommendation + notification
            'reading_timestamp' => $now->copy()->subMinutes(4)->toDateTimeString(),
        ]);

        $readingService->ingestForSensor($airSensor, [
            'client_event_id' => 'u5-air-latest',
            'air_humidity' => 62.0, // Normal (40..80%)
            'reading_timestamp' => $now->copy()->subMinutes(3)->toDateTimeString(),
        ]);
    }
}
