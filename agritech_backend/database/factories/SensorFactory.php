<?php

namespace Database\Factories;

use App\Models\Esp32Device;
use App\Models\Field;
use App\Models\Sensor;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Sensor>
 */
class SensorFactory extends Factory
{
    public function definition(): array
    {
        return [
            'field_id' => Field::factory(),
            'device_id' => Esp32Device::factory(),
            'serial_number' => 'SNS-'.fake()->unique()->bothify('####-????'),
            'sensor_type' => 'DHT22',
            'description' => 'Air temperature and humidity sensor',
            'unit_of_measure' => 'C / %',
            'status' => 'active',
            'installation_date' => now()->toDateString(),
        ];
    }
}
