<?php

namespace Database\Seeders;

use App\Models\Buyer;
use App\Models\Farmer;
use App\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database with baseline AgriTech accounts and exchange-rate setting.
     */
    public function run(): void
    {
        $this->call([
            ExchangeRateSettingSeeder::class,
            SensorTypeSeeder::class,
            DiseaseTreatmentSeeder::class,
            AgriculturalReferenceDataSeeder::class,
            AgriculturalRuleSeeder::class,
        ]);

        $admin = User::query()->firstOrCreate(
            ['email' => 'admin@agritech.local'],
            [
                'username' => 'agritech_admin',
                'first_name' => 'System',
                'last_name' => 'Admin',
                'password_hash' => Hash::make('Admin@123456'),
                'phone' => '+967700000001',
                'role' => 'admin',
                'account_status' => 'active',
                'registration_date' => now(),
            ],
        );

        $farmerUser = User::query()->firstOrCreate(
            ['email' => 'farmer@agritech.local'],
            [
                'username' => 'agritech_farmer',
                'first_name' => 'Demo',
                'last_name' => 'Farmer',
                'password_hash' => Hash::make('Farmer@123456'),
                'phone' => '+967700000002',
                'role' => 'farmer',
                'account_status' => 'active',
                'registration_date' => now(),
            ],
        );

        Farmer::query()->firstOrCreate(
            ['user_id' => $farmerUser->user_id],
            ['full_name' => 'Demo Farmer'],
        );

        $buyerUser = User::query()->firstOrCreate(
            ['email' => 'buyer@agritech.local'],
            [
                'username' => 'agritech_buyer',
                'first_name' => 'Demo',
                'last_name' => 'Buyer',
                'password_hash' => Hash::make('Buyer@123456'),
                'phone' => '+967700000003',
                'role' => 'buyer',
                'account_status' => 'active',
                'registration_date' => now(),
            ],
        );

        Buyer::query()->firstOrCreate(
            ['user_id' => $buyerUser->user_id],
            [
                'buyer_name' => 'Demo Buyer',
                'profile_status' => 'complete',
            ],
        );

        $this->call([
            BaselineDemoDataSeeder::class,
        ]);
    }
}
