<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE agricultural_rules (
                rule_id INTEGER PRIMARY KEY AUTOINCREMENT,

                rule_name TEXT NOT NULL,

                metric_type TEXT NOT NULL,

                min_threshold REAL NOT NULL,

                max_threshold REAL NOT NULL,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT chk_threshold_order
                    CHECK (min_threshold <= max_threshold)
            )
        ");

        DB::statement("
            CREATE INDEX idx_agricultural_rules_metric_type
            ON agricultural_rules(metric_type)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('agricultural_rules');
    }
};
