<?php

namespace App\Console\Commands;

use App\Services\ReservationOrderService;
use Illuminate\Console\Command;

class ExpireReservationOrdersCommand extends Command
{
    protected $signature = 'orders:expire';

    protected $description = 'Expire overdue pending/confirmed reservation order items, restore confirmed stock, and recompute order statuses.';

    public function handle(ReservationOrderService $orders): int
    {
        $result = $orders->expireOverdueItems();

        $this->info(sprintf(
            'Expired %d item(s) across %d order(s); restored stock for %d confirmed item(s).',
            $result['expired_items'],
            $result['affected_orders'],
            $result['stock_restored_items'],
        ));

        return self::SUCCESS;
    }
}
