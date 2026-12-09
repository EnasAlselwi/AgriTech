<?php

namespace Database\Factories;

use App\Models\Farm;
use App\Models\Farmer;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Farm>
 */
class FarmFactory extends Factory
{
    public function definition(): array
    {
        return [
            'farmer_id' => Farmer::factory(),
            'farm_name' => fake()->company().' Farm',
            'governorate' => 'Ibb',
            'district' => 'Hubaysh',
            'address' => fake()->streetAddress(),
            'crop_type' => 'Yemeni Coffee',
        ];
    }
}
