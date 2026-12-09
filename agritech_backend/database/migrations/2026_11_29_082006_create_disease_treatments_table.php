<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE disease_treatments (
                disease_id INTEGER NOT NULL,

                treatment_id INTEGER NOT NULL,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),

                PRIMARY KEY (disease_id, treatment_id),

                FOREIGN KEY (disease_id)
                    REFERENCES diseases(disease_id)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE,

                FOREIGN KEY (treatment_id)
                    REFERENCES treatments(treatment_id)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_disease_treatments_treatment_id
            ON disease_treatments(treatment_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('disease_treatments');
    }
};
