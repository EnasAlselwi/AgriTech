<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE disease_case_logs (
                case_id INTEGER PRIMARY KEY AUTOINCREMENT,

                farm_id INTEGER NOT NULL,

                disease_id INTEGER,

                detected_at TEXT NOT NULL DEFAULT (datetime('now')),

                confidence_score REAL NOT NULL
                    CHECK (
                        confidence_score >= 0.0
                        AND confidence_score <= 1.0
                    ),

                image_url TEXT,

                client_event_id TEXT UNIQUE,

                predicted_label TEXT,

                model_version TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (farm_id)
                    REFERENCES farms(farm_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (disease_id)
                    REFERENCES diseases(disease_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_case_logs_farm_detected
            ON disease_case_logs(farm_id, detected_at)
        ");

        DB::statement("
            CREATE INDEX idx_case_logs_disease_id
            ON disease_case_logs(disease_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('disease_case_logs');
    }
};
