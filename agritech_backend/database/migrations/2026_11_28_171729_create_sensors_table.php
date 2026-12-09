<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE sensors (
                sensor_id INTEGER PRIMARY KEY AUTOINCREMENT,

                field_id INTEGER NOT NULL,

                device_id INTEGER NOT NULL,

                serial_number TEXT NOT NULL UNIQUE,

                sensor_type TEXT NOT NULL,

                description TEXT,

                unit_of_measure TEXT NOT NULL,

                status TEXT NOT NULL DEFAULT 'active'
                    CHECK (
                        status IN (
                            'active',
                            'inactive',
                            'maintenance',
                            'error'
                        )
                    ),

                installation_date TEXT,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (field_id)
                    REFERENCES fields(field_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (device_id)
                    REFERENCES esp32_devices(device_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_sensors_field_id
            ON sensors(field_id)
        ");

        DB::statement("
            CREATE INDEX idx_sensors_device_id
            ON sensors(device_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('sensors');
    }
};
