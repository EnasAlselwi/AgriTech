<?php

namespace Database\Factories;

use App\Models\Farm;
use App\Models\Field;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Field>
 */
class FieldFactory extends Factory
{
    public function definition(): array
    {
        return [
            'farm_id' => Farm::factory(),
            'field_name' => 'Field '.fake()->unique()->bothify('##??'),
            'area_value' => 2.5,
            'area_unit' => 'hectare',
            'crop_type' => 'Yemeni Coffee',
            'notes' => null,
        ];
    }
}
