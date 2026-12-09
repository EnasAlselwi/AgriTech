<?php

namespace Database\Factories;

use App\Models\Farm;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Product>
 */
class ProductFactory extends Factory
{
    public function definition(): array
    {
        return [
            'farm_id' => Farm::factory(),
            'product_name' => 'Harazi Coffee '.fake()->unique()->word(),
            'description' => fake()->sentence(),
            'price' => 1000, // 10.00 in minor units (x100)
            'currency' => 'USD',
            'available_quantity' => 10000, // 10.000 kg in scaled milli-units (x1000)
            'unit_of_measure' => 'kg',
            'published_at' => null,
            'publication_status' => 'pending',
            'moderation_note' => null,
            'moderated_by' => null,
            'moderated_at' => null,
            'processing_method' => 'Natural',
            'agricultural_region' => 'Haraz',
        ];
    }

    public function approved(?User $admin = null): static
    {
        return $this->state(fn (): array => [
            'publication_status' => 'approved',
            'published_at' => now(),
            'moderated_by' => $admin?->user_id,
            'moderated_at' => now(),
        ]);
    }

    public function inCurrency(string $currency, int $priceMinor): static
    {
        return $this->state(fn (): array => [
            'currency' => $currency,
            'price' => $priceMinor,
        ]);
    }
}
