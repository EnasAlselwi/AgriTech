<?php

namespace App\Policies;

use App\Models\DiseaseCaseLog;
use App\Models\User;

class DiseaseCaseLogPolicy
{
    public function view(User $user, DiseaseCaseLog $caseLog): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        return $user->isFarmer() && $caseLog->farm?->farmer?->user_id === $user->user_id;
    }

    public function delete(User $user, DiseaseCaseLog $caseLog): bool
    {
        return $this->view($user, $caseLog);
    }
}
