<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE esp32_devices (
                device_id INTEGER PRIMARY KEY AUTOINCREMENT,

                device_code TEXT NOT NULL UNIQUE,

                device_name TEXT,

                status TEXT NOT NULL DEFAULT 'active'
                    CHECK (
                        status IN (
                            'active',
                            'inactive',
                            'maintenance',
                            'retired'
                        )
                    ),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now'))
            )
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('esp32_devices');
    }
};
