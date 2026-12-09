<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE treatments (
                treatment_id INTEGER PRIMARY KEY AUTOINCREMENT,

                treatment_name TEXT NOT NULL,

                treatment_type TEXT NOT NULL
                    CHECK (
                        treatment_type IN (
                            'chemical',
                            'organic',
                            'biological',
                            'preventive',
                            'cultural'
                        )
                    ),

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
            CREATE INDEX idx_treatments_reference_id
            ON treatments(reference_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('treatments');
    }
};
