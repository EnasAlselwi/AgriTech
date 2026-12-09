<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE agricultural_recommendations (
                recommendation_id INTEGER PRIMARY KEY AUTOINCREMENT,

                reading_id INTEGER NOT NULL,

                rule_id INTEGER,

                recommendation_text TEXT NOT NULL,

                recommended_at TEXT NOT NULL
                    DEFAULT (datetime('now')),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (reading_id)
                    REFERENCES sensor_readings(reading_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (rule_id)
                    REFERENCES agricultural_rules(rule_id)
                    ON DELETE SET NULL
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE UNIQUE INDEX uq_rec_reading_rule
            ON agricultural_recommendations(reading_id, rule_id)
            WHERE rule_id IS NOT NULL
        ");

        DB::statement("
            CREATE INDEX idx_agri_recs_reading_id
            ON agricultural_recommendations(reading_id)
        ");

        DB::statement("
            CREATE INDEX idx_agri_recs_rule_id
            ON agricultural_recommendations(rule_id)
        ");

        DB::statement("
            CREATE INDEX idx_agri_recs_recommended_at
            ON agricultural_recommendations(recommended_at)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('agricultural_recommendations');
    }
};
