<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    protected static ?string $password;

    public function definition(): array
    {
        return [
            'username' => fake()->unique()->userName(),
            'first_name' => fake()->firstName(),
            'last_name' => fake()->lastName(),
            'email' => fake()->unique()->safeEmail(),
            'password_hash' => static::$password ??= Hash::make('password'),
            'phone' => fake()->unique()->numerify('+9677########'),
            'role' => 'farmer',
            'account_status' => 'active',
            'registration_date' => now(),
        ];
    }

    public function admin(): static
    {
        return $this->state(fn (): array => [
            'role' => 'admin',
        ]);
    }

    public function farmer(): static
    {
        return $this->state(fn (): array => [
            'role' => 'farmer',
        ]);
    }

    public function buyer(): static
    {
        return $this->state(fn (): array => [
            'role' => 'buyer',
        ]);
    }

    public function suspended(): static
    {
        return $this->state(fn (): array => [
            'account_status' => 'suspended',
        ]);
    }
}
