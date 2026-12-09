<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE product_reviews (
                review_id INTEGER PRIMARY KEY AUTOINCREMENT,

                reservation_order_id INTEGER NOT NULL,

                product_id INTEGER NOT NULL,

                buyer_id INTEGER NOT NULL,

                rating_stars INTEGER NOT NULL
                    CHECK (rating_stars BETWEEN 1 AND 5),

                comment TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT uq_review_order_product
                    UNIQUE (reservation_order_id, product_id),

                FOREIGN KEY (reservation_order_id, buyer_id)
                    REFERENCES reservation_orders(reservation_order_id, buyer_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (reservation_order_id, product_id)
                    REFERENCES order_details(reservation_order_id, product_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (product_id)
                    REFERENCES products(product_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_product_reviews_product_created
            ON product_reviews(product_id, created_at)
        ");

        DB::statement("
            CREATE INDEX idx_product_reviews_buyer_id
            ON product_reviews(buyer_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('product_reviews');
    }
};
