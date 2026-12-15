<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('sensor_types')) {
            Schema::create('sensor_types', function (Blueprint $table): void {
                $table->id('sensor_type_id');
                $table->string('code', 64)->unique();
                $table->string('name_ar', 160);
                $table->string('name_en', 160);
                $table->string('default_unit', 64);
                $table->text('measurement_fields'); // JSON array of supported measurement keys
                $table->text('description_ar')->nullable();
                $table->text('description_en')->nullable();
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }

        if (DB::getDriverName() === 'sqlite') {
            if (! Schema::hasColumn('esp32_devices', 'farmer_id')) {
                DB::statement(
                    'ALTER TABLE esp32_devices ADD COLUMN farmer_id INTEGER NULL REFERENCES farmers(farmer_id) ON DELETE RESTRICT ON UPDATE CASCADE'
                );
            }
            if (! Schema::hasColumn('esp32_devices', 'connection_state')) {
                DB::statement(
                    "ALTER TABLE esp32_devices ADD COLUMN connection_state TEXT NOT NULL DEFAULT 'not_connected' CHECK (connection_state IN ('not_connected', 'connected', 'disconnected'))"
                );
            }
            if (! Schema::hasColumn('esp32_devices', 'last_seen_at')) {
                DB::statement('ALTER TABLE esp32_devices ADD COLUMN last_seen_at TEXT NULL');
            }
            if (! Schema::hasColumn('esp32_devices', 'firmware_version')) {
                DB::statement('ALTER TABLE esp32_devices ADD COLUMN firmware_version TEXT NULL');
            }
            DB::statement('CREATE INDEX IF NOT EXISTS idx_esp32_devices_farmer_id ON esp32_devices(farmer_id)');

            if (! Schema::hasColumn('sensors', 'connection_state')) {
                DB::statement(
                    "ALTER TABLE sensors ADD COLUMN connection_state TEXT NOT NULL DEFAULT 'not_connected' CHECK (connection_state IN ('not_connected', 'connected', 'disconnected'))"
                );
            }
            if (! Schema::hasColumn('sensors', 'last_seen_at')) {
                DB::statement('ALTER TABLE sensors ADD COLUMN last_seen_at TEXT NULL');
            }

            if (! Schema::hasColumn('sensor_readings', 'soil_moisture_raw_adc')) {
                DB::statement(
                    'ALTER TABLE sensor_readings ADD COLUMN soil_moisture_raw_adc INTEGER NULL CHECK (soil_moisture_raw_adc IS NULL OR (soil_moisture_raw_adc >= 0 AND soil_moisture_raw_adc <= 4095))'
                );
            }
        } else {
            Schema::table('esp32_devices', function (Blueprint $table): void {
                if (! Schema::hasColumn('esp32_devices', 'farmer_id')) {
                    $table->unsignedBigInteger('farmer_id')->nullable()->after('device_id');
                    $table->foreign('farmer_id', 'fk_esp32_devices_farmer_id')
                        ->references('farmer_id')
                        ->on('farmers')
                        ->restrictOnDelete()
                        ->cascadeOnUpdate();
                    $table->index('farmer_id', 'idx_esp32_devices_farmer_id');
                }
                if (! Schema::hasColumn('esp32_devices', 'connection_state')) {
                    $table->string('connection_state', 32)->default('not_connected')->after('status');
                }
                if (! Schema::hasColumn('esp32_devices', 'last_seen_at')) {
                    $table->timestamp('last_seen_at')->nullable()->after('connection_state');
                }
                if (! Schema::hasColumn('esp32_devices', 'firmware_version')) {
                    $table->string('firmware_version', 64)->nullable()->after('last_seen_at');
                }
            });

            Schema::table('sensors', function (Blueprint $table): void {
                if (! Schema::hasColumn('sensors', 'connection_state')) {
                    $table->string('connection_state', 32)->default('not_connected')->after('status');
                }
                if (! Schema::hasColumn('sensors', 'last_seen_at')) {
                    $table->timestamp('last_seen_at')->nullable()->after('connection_state');
                }
            });

            Schema::table('sensor_readings', function (Blueprint $table): void {
                if (! Schema::hasColumn('sensor_readings', 'soil_moisture_raw_adc')) {
                    $table->unsignedSmallInteger('soil_moisture_raw_adc')->nullable()->after('soil_humidity');
                }
            });
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() === 'sqlite') {
            DB::statement('DROP INDEX IF EXISTS idx_esp32_devices_farmer_id');

            if (Schema::hasColumn('sensor_readings', 'soil_moisture_raw_adc')) {
                Schema::table('sensor_readings', function (Blueprint $table): void {
                    $table->dropColumn('soil_moisture_raw_adc');
                });
            }

            Schema::table('sensors', function (Blueprint $table): void {
                $cols = array_values(array_filter(
                    ['last_seen_at', 'connection_state'],
                    fn (string $c) => Schema::hasColumn('sensors', $c)
                ));
                if ($cols !== []) {
                    $table->dropColumn($cols);
                }
            });

            if (Schema::hasColumn('esp32_devices', 'farmer_id')) {
                DB::statement('PRAGMA foreign_keys = OFF');
                try {
                    DB::unprepared(<<<'SQL'
CREATE TABLE __rollback_esp32_devices (
    device_id INTEGER PRIMARY KEY AUTOINCREMENT,
    device_code TEXT NOT NULL UNIQUE,
    device_name TEXT,
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'maintenance', 'retired')),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);
INSERT INTO __rollback_esp32_devices (device_id, device_code, device_name, status, created_at, updated_at)
SELECT device_id, device_code, device_name, status, created_at, updated_at FROM esp32_devices;
DROP TABLE esp32_devices;
ALTER TABLE __rollback_esp32_devices RENAME TO esp32_devices;
SQL);
                } finally {
                    DB::statement('PRAGMA foreign_keys = ON');
                }
            }
        } else {
            Schema::table('sensor_readings', function (Blueprint $table): void {
                if (Schema::hasColumn('sensor_readings', 'soil_moisture_raw_adc')) {
                    $table->dropColumn('soil_moisture_raw_adc');
                }
            });
            Schema::table('sensors', function (Blueprint $table): void {
                $table->dropColumn(['connection_state', 'last_seen_at']);
            });
            Schema::table('esp32_devices', function (Blueprint $table): void {
                $table->dropForeign('fk_esp32_devices_farmer_id');
                $table->dropIndex('idx_esp32_devices_farmer_id');
                $table->dropColumn(['farmer_id', 'connection_state', 'last_seen_at', 'firmware_version']);
            });
        }

        Schema::dropIfExists('sensor_types');
    }
};
