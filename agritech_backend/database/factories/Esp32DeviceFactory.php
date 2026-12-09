<?php

namespace Database\Factories;

use App\Models\Esp32Device;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Esp32Device>
 */
class Esp32DeviceFactory extends Factory
{
    public function definition(): array
    {
        return [
            'device_code' => 'ESP32-'.fake()->unique()->bothify('####-????'),
            'device_name' => 'Field Controller '.fake()->numberBetween(1, 99),
            'status' => 'active',
        ];
    }
}
