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
            ReferenceDataSeeder::class,
            SensorTypeSeeder::class,
        ]);

        $admin = User::query()->where('email', 'admin@agritech.local')->first();
        if (! $admin) {
            $admin = new User([
                'username' => 'agritech_admin',
                'first_name' => 'System',
                'last_name' => 'Admin',
                'email' => 'admin@agritech.local',
                'password_hash' => Hash::make('Admin@123456'),
                'phone' => '+967700000001',
                'registration_date' => now(),
            ]);
            $admin->role = 'admin';
            $admin->account_status = 'active';
            $admin->save();
        }

        $farmerUser = User::query()->where('email', 'farmer@agritech.local')->first();
        if (! $farmerUser) {
            $farmerUser = new User([
                'username' => 'agritech_farmer',
                'first_name' => 'Demo',
                'last_name' => 'Farmer',
                'email' => 'farmer@agritech.local',
                'password_hash' => Hash::make('Farmer@123456'),
                'phone' => '+967700000002',
                'registration_date' => now(),
            ]);
            $farmerUser->role = 'farmer';
            $farmerUser->account_status = 'active';
            $farmerUser->save();
        }

        Farmer::query()->firstOrCreate(
            ['user_id' => $farmerUser->user_id],
            ['full_name' => 'Demo Farmer'],
        );

        $buyerUser = User::query()->where('email', 'buyer@agritech.local')->first();
        if (! $buyerUser) {
            $buyerUser = new User([
                'username' => 'agritech_buyer',
                'first_name' => 'Demo',
                'last_name' => 'Buyer',
                'email' => 'buyer@agritech.local',
                'password_hash' => Hash::make('Buyer@123456'),
                'phone' => '+967700000003',
                'registration_date' => now(),
            ]);
            $buyerUser->role = 'buyer';
            $buyerUser->account_status = 'active';
            $buyerUser->save();
        }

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
