<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE fields (
                field_id INTEGER PRIMARY KEY AUTOINCREMENT,

                farm_id INTEGER NOT NULL,

                field_name TEXT NOT NULL,

                area_value REAL
                    CHECK (area_value IS NULL OR area_value > 0),

                area_unit TEXT
                    CHECK (
                        area_unit IS NULL
                        OR area_unit IN ('m2', 'hectare', 'acre')
                    ),

                crop_type TEXT,
                notes TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT uq_field_name_per_farm
                    UNIQUE (farm_id, field_name),

                CONSTRAINT chk_field_area_pair
                    CHECK (
                        (area_value IS NULL AND area_unit IS NULL)
                        OR (area_value IS NOT NULL AND area_unit IS NOT NULL)
                    ),

                FOREIGN KEY (farm_id)
                    REFERENCES farms(farm_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('fields');
    }
};
