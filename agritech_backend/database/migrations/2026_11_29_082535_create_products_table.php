<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE products (
                product_id INTEGER PRIMARY KEY AUTOINCREMENT,

                farm_id INTEGER NOT NULL,

                product_name TEXT NOT NULL,

                description TEXT,

                price INTEGER NOT NULL
                    CHECK (price >= 0),

                currency TEXT NOT NULL DEFAULT 'YER'
                    CHECK (currency IN ('USD', 'YER')),

                available_quantity INTEGER NOT NULL DEFAULT 0
                    CHECK (available_quantity >= 0),

                unit_of_measure TEXT NOT NULL DEFAULT 'kg'
                    CHECK (
                        unit_of_measure IN ('kg', 'g', 'liter', 'box', 'unit')
                    ),

                published_at TEXT,

                publication_status TEXT NOT NULL DEFAULT 'pending'
                    CHECK (
                        publication_status IN (
                            'pending',
                            'approved',
                            'rejected',
                            'suspended'
                        )
                    ),

                moderation_note TEXT,

                moderated_by INTEGER,

                moderated_at TEXT,

                processing_method TEXT,

                agricultural_region TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (farm_id)
                    REFERENCES farms(farm_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (moderated_by)
                    REFERENCES users(user_id)
                    ON DELETE SET NULL
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_products_farm_id
            ON products(farm_id)
        ");

        DB::statement("
            CREATE INDEX idx_products_status_published
            ON products(publication_status, published_at)
        ");

        DB::statement("
            CREATE INDEX idx_products_moderated_by
            ON products(moderated_by)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('products');
    }
};
