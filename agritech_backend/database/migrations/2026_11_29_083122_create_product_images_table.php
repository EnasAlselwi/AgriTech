<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE product_images (
                image_id INTEGER PRIMARY KEY AUTOINCREMENT,

                product_id INTEGER NOT NULL,

                image_url TEXT NOT NULL,

                is_primary INTEGER NOT NULL DEFAULT 0
                    CHECK (is_primary IN (0, 1)),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (product_id)
                    REFERENCES products(product_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE UNIQUE INDEX uq_product_primary_image
            ON product_images(product_id)
            WHERE is_primary = 1
        ");

        DB::statement("
            CREATE INDEX idx_product_images_product_id
            ON product_images(product_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('product_images');
    }
};
