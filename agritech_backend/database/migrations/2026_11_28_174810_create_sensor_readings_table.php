<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE sensor_readings (
                reading_id INTEGER PRIMARY KEY AUTOINCREMENT,

                sensor_id INTEGER NOT NULL,

                temperature REAL,

                air_humidity REAL,

                soil_humidity REAL,

                reading_timestamp TEXT NOT NULL
                    DEFAULT (datetime('now')),

                sync_status TEXT NOT NULL DEFAULT 'synced'
                    CHECK (
                        sync_status IN ('synced', 'pending', 'failed')
                    ),

                client_event_id TEXT UNIQUE,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (sensor_id)
                    REFERENCES sensors(sensor_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_sensor_readings_sensor_ts
            ON sensor_readings(sensor_id, reading_timestamp)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('sensor_readings');
    }
};
