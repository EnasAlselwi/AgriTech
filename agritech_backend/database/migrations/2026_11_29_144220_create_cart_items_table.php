<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE cart_items (
                cart_item_id INTEGER PRIMARY KEY AUTOINCREMENT,

                cart_id INTEGER NOT NULL,
                product_id INTEGER NOT NULL,

                quantity INTEGER NOT NULL
                    CHECK (quantity > 0),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT uq_cart_product
                    UNIQUE (cart_id, product_id),

                FOREIGN KEY (cart_id)
                    REFERENCES carts(cart_id)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE,

                FOREIGN KEY (product_id)
                    REFERENCES products(product_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_cart_items_product_id
            ON cart_items(product_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('cart_items');
    }
};
