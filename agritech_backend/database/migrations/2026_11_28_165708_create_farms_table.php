<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE farms (
                farm_id INTEGER PRIMARY KEY AUTOINCREMENT,

                farmer_id INTEGER NOT NULL,

                farm_name TEXT NOT NULL,
                governorate TEXT NOT NULL,
                district TEXT NOT NULL,

                address TEXT,
                crop_type TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (farmer_id)
                    REFERENCES farmers(farmer_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_farms_farmer_id
            ON farms(farmer_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('farms');
    }
};
