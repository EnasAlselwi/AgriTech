<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() === 'sqlite') {
            if (! Schema::hasColumn('governorates', 'admin_type')) {
                DB::statement(
                    "ALTER TABLE governorates ADD COLUMN admin_type TEXT NOT NULL DEFAULT 'governorate' CHECK (admin_type IN ('governorate', 'capital_municipality'))"
                );
            }
            if (! Schema::hasColumn('governorates', 'iso_code')) {
                DB::statement('ALTER TABLE governorates ADD COLUMN iso_code TEXT NULL');
            }
            if (! Schema::hasColumn('governorates', 'pcode')) {
                DB::statement('ALTER TABLE governorates ADD COLUMN pcode TEXT NULL');
            }

            DB::statement('CREATE INDEX IF NOT EXISTS idx_governorates_admin_type ON governorates(admin_type)');
            DB::statement('CREATE UNIQUE INDEX IF NOT EXISTS uq_governorates_iso_code ON governorates(iso_code) WHERE iso_code IS NOT NULL');
            DB::statement('CREATE UNIQUE INDEX IF NOT EXISTS uq_governorates_pcode ON governorates(pcode) WHERE pcode IS NOT NULL');

            if (! Schema::hasColumn('districts', 'pcode')) {
                DB::statement('ALTER TABLE districts ADD COLUMN pcode TEXT NULL');
            }
            if (! Schema::hasColumn('districts', 'is_official')) {
                DB::statement('ALTER TABLE districts ADD COLUMN is_official INTEGER NOT NULL DEFAULT 1');
            }

            DB::statement('CREATE UNIQUE INDEX IF NOT EXISTS uq_districts_pcode ON districts(pcode) WHERE pcode IS NOT NULL');
            DB::statement('CREATE INDEX IF NOT EXISTS idx_districts_is_official ON districts(is_official)');
        } else {
            Schema::table('governorates', function (Blueprint $table): void {
                if (! Schema::hasColumn('governorates', 'admin_type')) {
                    $table->string('admin_type', 32)->default('governorate')->after('code')->index('idx_governorates_admin_type');
                }
                if (! Schema::hasColumn('governorates', 'iso_code')) {
                    $table->string('iso_code', 16)->nullable()->after('admin_type')->unique('uq_governorates_iso_code');
                }
                if (! Schema::hasColumn('governorates', 'pcode')) {
                    $table->string('pcode', 16)->nullable()->after('iso_code')->unique('uq_governorates_pcode');
                }
            });

            Schema::table('districts', function (Blueprint $table): void {
                if (! Schema::hasColumn('districts', 'pcode')) {
                    $table->string('pcode', 16)->nullable()->after('code')->unique('uq_districts_pcode');
                }
                if (! Schema::hasColumn('districts', 'is_official')) {
                    $table->boolean('is_official')->default(true)->after('is_active')->index('idx_districts_is_official');
                }
            });
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() === 'sqlite') {
            DB::statement('DROP INDEX IF EXISTS uq_districts_pcode');
            DB::statement('DROP INDEX IF EXISTS idx_districts_is_official');
            DB::statement('DROP INDEX IF EXISTS uq_governorates_pcode');
            DB::statement('DROP INDEX IF EXISTS uq_governorates_iso_code');
            DB::statement('DROP INDEX IF EXISTS idx_governorates_admin_type');

            Schema::table('districts', function (Blueprint $table): void {
                $cols = array_values(array_filter(['is_official', 'pcode'], fn (string $c) => Schema::hasColumn('districts', $c)));
                if ($cols !== []) {
                    $table->dropColumn($cols);
                }
            });

            Schema::table('governorates', function (Blueprint $table): void {
                $cols = array_values(array_filter(['pcode', 'iso_code', 'admin_type'], fn (string $c) => Schema::hasColumn('governorates', $c)));
                if ($cols !== []) {
                    $table->dropColumn($cols);
                }
            });
        } else {
            Schema::table('districts', function (Blueprint $table): void {
                $table->dropUnique('uq_districts_pcode');
                $table->dropIndex('idx_districts_is_official');
                $table->dropColumn(['pcode', 'is_official']);
            });

            Schema::table('governorates', function (Blueprint $table): void {
                $table->dropUnique('uq_governorates_pcode');
                $table->dropUnique('uq_governorates_iso_code');
                $table->dropIndex('idx_governorates_admin_type');
                $table->dropColumn(['pcode', 'iso_code', 'admin_type']);
            });
        }
    }
};
