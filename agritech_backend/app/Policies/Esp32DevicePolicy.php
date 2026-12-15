<?php

namespace App\Policies;

use App\Models\Esp32Device;
use App\Models\User;

class Esp32DevicePolicy
{
    public function viewAny(User $user): bool
    {
        return $user->isFarmer() || $user->isAdmin();
    }

    public function create(User $user): bool
    {
        return $user->isFarmer() || $user->isAdmin();
    }

    public function view(User $user, Esp32Device $device): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        if (! $user->isFarmer()) {
            return false;
        }

        if ($device->farmer?->user_id === $user->user_id) {
            return true;
        }

        // Also allow viewing a board if one of the farmer's own field sensors is assigned to it
        return $device->sensors()
            ->whereHas('field.farm.farmer', fn ($q) => $q->where('user_id', $user->user_id))
            ->exists();
    }

    public function update(User $user, Esp32Device $device): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $user->isFarmer() && $device->farmer?->user_id === $user->user_id;
    }

    public function assignSensor(User $user, Esp32Device $device): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        if (! $user->isFarmer()) {
            return false;
        }

        // Farmer can assign sensors to their own board or an unassigned admin-provisioned board
        return $device->farmer_id === null || $device->farmer?->user_id === $user->user_id;
    }
}
