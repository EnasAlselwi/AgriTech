<?php

namespace App\Policies;

use App\Models\SupportTicket;
use App\Models\User;

class SupportTicketPolicy
{
    public function view(User $user, SupportTicket $ticket): bool
    {
        return $user->isAdmin() || (int) $ticket->user_id === (int) $user->user_id;
    }

    public function reply(User $user, SupportTicket $ticket): bool
    {
        return $user->isAdmin() || (int) $ticket->user_id === (int) $user->user_id;
    }

    public function attach(User $user, SupportTicket $ticket): bool
    {
        return $user->isAdmin() || (int) $ticket->user_id === (int) $user->user_id;
    }

    public function updateStatus(User $user, SupportTicket $ticket): bool
    {
        return $user->isAdmin();
    }

    public function assign(User $user, SupportTicket $ticket): bool
    {
        return $user->isAdmin();
    }
}
