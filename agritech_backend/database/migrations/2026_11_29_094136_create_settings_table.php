<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE settings (
                setting_id INTEGER PRIMARY KEY AUTOINCREMENT,

                setting_key TEXT NOT NULL UNIQUE,

                setting_value TEXT,

                value_type TEXT NOT NULL DEFAULT 'string'
                    CHECK (
                        value_type IN (
                            'string',
                            'number',
                            'boolean',
                            'json'
                        )
                    ),

                description TEXT,

                is_public INTEGER NOT NULL DEFAULT 0
                    CHECK (is_public IN (0, 1)),

                updated_by INTEGER,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (updated_by)
                    REFERENCES users(user_id)
                    ON DELETE SET NULL
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_settings_updated_by
            ON settings(updated_by)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('settings');
    }
};
