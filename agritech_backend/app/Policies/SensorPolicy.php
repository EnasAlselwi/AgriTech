<?php

namespace App\Policies;

use App\Models\Sensor;
use App\Models\User;

class SensorPolicy
{
    public function view(User $user, Sensor $sensor): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $user->isFarmer() && $sensor->field?->farm?->farmer?->user_id === $user->user_id;
    }

    public function update(User $user, Sensor $sensor): bool
    {
        return $this->view($user, $sensor);
    }

    public function delete(User $user, Sensor $sensor): bool
    {
        return $this->view($user, $sensor);
    }
}
