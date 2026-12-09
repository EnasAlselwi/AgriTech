<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE reservation_orders (
                reservation_order_id INTEGER PRIMARY KEY AUTOINCREMENT,

                buyer_id INTEGER NOT NULL,

                currency TEXT NOT NULL
                    CHECK (currency IN ('USD', 'YER')),

                total_price INTEGER NOT NULL
                    CHECK (total_price >= 0),

                exchange_rate_usd_to_yer INTEGER NOT NULL
                    CHECK (exchange_rate_usd_to_yer > 0),

                exchange_rate_effective_at TEXT NOT NULL,

                order_date TEXT NOT NULL DEFAULT (datetime('now')),

                reservation_expires_at TEXT NOT NULL,

                order_status TEXT NOT NULL DEFAULT 'pending'
                    CHECK (
                        order_status IN (
                            'pending',
                            'confirmed',
                            'completed',
                            'cancelled',
                            'expired'
                        )
                    ),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT uq_order_buyer
                    UNIQUE (reservation_order_id, buyer_id),

                CONSTRAINT chk_order_expiry_after_date
                    CHECK (reservation_expires_at > order_date),

                FOREIGN KEY (buyer_id)
                    REFERENCES buyers(buyer_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_orders_buyer_status_date
            ON reservation_orders(buyer_id, order_status, order_date)
        ");

        DB::statement("
            CREATE INDEX idx_orders_status_expires
            ON reservation_orders(order_status, reservation_expires_at)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('reservation_orders');
    }
};
