<?php

namespace App\Policies;

use App\Models\Field;
use App\Models\User;

class FieldPolicy
{
    public function view(User $user, Field $field): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $user->isFarmer() && $field->farm?->farmer?->user_id === $user->user_id;
    }

    public function update(User $user, Field $field): bool
    {
        return $this->view($user, $field);
    }

    public function delete(User $user, Field $field): bool
    {
        return $this->view($user, $field);
    }
}
