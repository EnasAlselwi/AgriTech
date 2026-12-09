<?php

namespace App\Policies;

use App\Models\Farm;
use App\Models\User;

class FarmPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->isFarmer() || $user->isAdmin();
    }

    public function view(User $user, Farm $farm): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $user->isFarmer() && $farm->farmer?->user_id === $user->user_id;
    }

    public function create(User $user): bool
    {
        return $user->isFarmer();
    }

    public function update(User $user, Farm $farm): bool
    {
        return $this->view($user, $farm);
    }

    public function delete(User $user, Farm $farm): bool
    {
        return $this->view($user, $farm);
    }
}
