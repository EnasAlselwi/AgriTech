<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE diseases (
                disease_id INTEGER PRIMARY KEY AUTOINCREMENT,

                name_ar TEXT NOT NULL,

                name_en TEXT,

                scientific_name TEXT,

                description TEXT,

                reference_id INTEGER,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (reference_id)
                    REFERENCES agricultural_references(reference_id)
                    ON DELETE SET NULL
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_diseases_reference_id
            ON diseases(reference_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('diseases');
    }
};
