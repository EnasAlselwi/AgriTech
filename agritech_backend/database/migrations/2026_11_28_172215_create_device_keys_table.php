<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE device_keys (
                key_id INTEGER PRIMARY KEY AUTOINCREMENT,

                device_id INTEGER NOT NULL,

                key_hash TEXT NOT NULL UNIQUE,

                issued_at TEXT NOT NULL DEFAULT (datetime('now')),

                expires_at TEXT,

                revoked INTEGER NOT NULL DEFAULT 0
                    CHECK (revoked IN (0, 1)),

                revoked_at TEXT,

                last_used_at TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                CONSTRAINT chk_device_key_expiry
                    CHECK (expires_at IS NULL OR expires_at > issued_at),

                FOREIGN KEY (device_id)
                    REFERENCES esp32_devices(device_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_device_keys_device_revoked
            ON device_keys(device_id, revoked)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('device_keys');
    }
};
