<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE order_details (
                order_detail_id INTEGER PRIMARY KEY AUTOINCREMENT,

                reservation_order_id INTEGER NOT NULL,

                product_id INTEGER NOT NULL,

                requested_quantity INTEGER NOT NULL
                    CHECK (requested_quantity > 0),

                unit_price INTEGER NOT NULL
                    CHECK (unit_price >= 0),

                item_status TEXT NOT NULL DEFAULT 'pending'
                    CHECK (
                        item_status IN (
                            'pending',
                            'confirmed',
                            'completed',
                            'cancelled',
                            'expired'
                        )
                    ),

                description TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT uq_order_product
                    UNIQUE (reservation_order_id, product_id),

                FOREIGN KEY (reservation_order_id)
                    REFERENCES reservation_orders(reservation_order_id)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE,

                FOREIGN KEY (product_id)
                    REFERENCES products(product_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_order_details_order_id
            ON order_details(reservation_order_id)
        ");

        DB::statement("
            CREATE INDEX idx_order_details_product_id
            ON order_details(product_id)
        ");

        DB::statement("
            CREATE INDEX idx_order_details_item_status
            ON order_details(item_status)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('order_details');
    }
};
