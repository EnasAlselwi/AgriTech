<?php

namespace App\Policies;

use App\Models\Product;
use App\Models\User;

class ProductPolicy
{
    public function create(User $user): bool
    {
        return $user->isFarmer();
    }

    public function update(User $user, Product $product): bool
    {
        return $user->isFarmer() && $product->farm?->farmer?->user_id === $user->user_id;
    }

    public function delete(User $user, Product $product): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $this->update($user, $product);
    }

    public function moderate(User $user, Product $product): bool
    {
        return $user->isAdmin();
    }
}
