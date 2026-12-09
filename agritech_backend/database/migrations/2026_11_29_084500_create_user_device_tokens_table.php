<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE user_device_tokens (
                device_token_id INTEGER PRIMARY KEY AUTOINCREMENT,

                user_id INTEGER NOT NULL,

                fcm_token TEXT NOT NULL UNIQUE,

                platform TEXT NOT NULL
                    CHECK (platform IN ('android', 'ios', 'web')),

                device_name TEXT,

                is_active INTEGER NOT NULL DEFAULT 1
                    CHECK (is_active IN (0, 1)),

                last_used_at TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (user_id)
                    REFERENCES users(user_id)
                    ON DELETE CASCADE
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_user_device_tokens_user_active
            ON user_device_tokens(user_id, is_active)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('user_device_tokens');
    }
};
