<?php

namespace Database\Factories;

use App\Models\Buyer;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Buyer>
 */
class BuyerFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory()->buyer(),
            'buyer_name' => fake()->name(),
            'profile_status' => 'complete',
        ];
    }

    public function incomplete(): static
    {
        return $this->state(fn (): array => [
            'profile_status' => 'incomplete',
        ]);
    }
}
