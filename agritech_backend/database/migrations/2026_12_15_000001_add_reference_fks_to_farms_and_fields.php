<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // 1. Add parent-lookup & composite uniqueness indexes on reference tables
        Schema::table('districts', function (Blueprint $table): void {
            $table->index('governorate_id', 'idx_districts_governorate_id');
            $table->unique(['governorate_id', 'district_id'], 'uq_districts_gov_district');
        });

        Schema::table('crops', function (Blueprint $table): void {
            $table->index('category_id', 'idx_crops_category_id');
        });

        Schema::table('crop_varieties', function (Blueprint $table): void {
            $table->index('crop_id', 'idx_crop_varieties_crop_id');
            $table->unique(['crop_id', 'variety_id'], 'uq_crop_varieties_crop_variety');
        });

        // 2. Add nullable reference FK columns without rebuilding existing farms/fields tables
        if (DB::getDriverName() === 'sqlite') {
            if (! Schema::hasColumn('farms', 'governorate_id')) {
                DB::statement(
                    'ALTER TABLE farms ADD COLUMN governorate_id INTEGER NULL REFERENCES governorates(governorate_id) ON DELETE RESTRICT ON UPDATE CASCADE'
                );
            }
            if (! Schema::hasColumn('farms', 'district_id')) {
                DB::statement(
                    'ALTER TABLE farms ADD COLUMN district_id INTEGER NULL REFERENCES districts(district_id) ON DELETE RESTRICT ON UPDATE CASCADE'
                );
            }

            DB::statement('CREATE INDEX IF NOT EXISTS idx_farms_governorate_id ON farms(governorate_id)');
            DB::statement('CREATE INDEX IF NOT EXISTS idx_farms_district_id ON farms(district_id)');
            DB::statement('CREATE INDEX IF NOT EXISTS idx_farms_gov_dist ON farms(governorate_id, district_id)');

            if (! Schema::hasColumn('fields', 'crop_id')) {
                DB::statement(
                    'ALTER TABLE fields ADD COLUMN crop_id INTEGER NULL REFERENCES crops(crop_id) ON DELETE RESTRICT ON UPDATE CASCADE'
                );
            }
            if (! Schema::hasColumn('fields', 'variety_id')) {
                DB::statement(
                    'ALTER TABLE fields ADD COLUMN variety_id INTEGER NULL REFERENCES crop_varieties(variety_id) ON DELETE RESTRICT ON UPDATE CASCADE'
                );
            }

            DB::statement('CREATE INDEX IF NOT EXISTS idx_fields_crop_id ON fields(crop_id)');
            DB::statement('CREATE INDEX IF NOT EXISTS idx_fields_variety_id ON fields(variety_id)');
            DB::statement('CREATE INDEX IF NOT EXISTS idx_fields_crop_variety ON fields(crop_id, variety_id)');
        } else {
            Schema::table('farms', function (Blueprint $table): void {
                if (! Schema::hasColumn('farms', 'governorate_id')) {
                    $table->unsignedBigInteger('governorate_id')->nullable()->after('governorate');
                    $table->foreign('governorate_id', 'fk_farms_governorate_id')
                        ->references('governorate_id')
                        ->on('governorates')
                        ->restrictOnDelete()
                        ->cascadeOnUpdate();
                    $table->index('governorate_id', 'idx_farms_governorate_id');
                }

                if (! Schema::hasColumn('farms', 'district_id')) {
                    $table->unsignedBigInteger('district_id')->nullable()->after('district');
                    $table->foreign('district_id', 'fk_farms_district_id')
                        ->references('district_id')
                        ->on('districts')
                        ->restrictOnDelete()
                        ->cascadeOnUpdate();
                    $table->index('district_id', 'idx_farms_district_id');
                }

                $table->index(['governorate_id', 'district_id'], 'idx_farms_gov_dist');
            });

            Schema::table('fields', function (Blueprint $table): void {
                if (! Schema::hasColumn('fields', 'crop_id')) {
                    $table->unsignedBigInteger('crop_id')->nullable()->after('crop_type');
                    $table->foreign('crop_id', 'fk_fields_crop_id')
                        ->references('crop_id')
                        ->on('crops')
                        ->restrictOnDelete()
                        ->cascadeOnUpdate();
                    $table->index('crop_id', 'idx_fields_crop_id');
                }

                if (! Schema::hasColumn('fields', 'variety_id')) {
                    $table->unsignedBigInteger('variety_id')->nullable()->after('crop_id');
                    $table->foreign('variety_id', 'fk_fields_variety_id')
                        ->references('variety_id')
                        ->on('crop_varieties')
                        ->restrictOnDelete()
                        ->cascadeOnUpdate();
                    $table->index('variety_id', 'idx_fields_variety_id');
                }

                $table->index(['crop_id', 'variety_id'], 'idx_fields_crop_variety');
            });
        }

        // 3. Safe exact-match backfill for any pre-existing farms & fields (unresolved rows remain NULL)
        $this->backfillExistingFarms();
        $this->backfillExistingFields();

        // 4. Database-level cross-column hierarchy triggers (SQLite)
        if (DB::getDriverName() === 'sqlite') {
            $this->createSqliteIntegrityTriggers();
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() === 'sqlite') {
            DB::unprepared('DROP TRIGGER IF EXISTS trg_farms_geo_hierarchy_insert');
            DB::unprepared('DROP TRIGGER IF EXISTS trg_farms_geo_hierarchy_update');
            DB::unprepared('DROP TRIGGER IF EXISTS trg_districts_gov_consistency_update');
            DB::unprepared('DROP TRIGGER IF EXISTS trg_fields_crop_hierarchy_insert');
            DB::unprepared('DROP TRIGGER IF EXISTS trg_fields_crop_hierarchy_update');
            DB::unprepared('DROP TRIGGER IF EXISTS trg_crop_varieties_crop_consistency_update');

            DB::statement('DROP INDEX IF EXISTS idx_fields_crop_variety');
            DB::statement('DROP INDEX IF EXISTS idx_fields_variety_id');
            DB::statement('DROP INDEX IF EXISTS idx_fields_crop_id');

            DB::statement('DROP INDEX IF EXISTS idx_farms_gov_dist');
            DB::statement('DROP INDEX IF EXISTS idx_farms_district_id');
            DB::statement('DROP INDEX IF EXISTS idx_farms_governorate_id');

            // Safe SQLite rollback preserving all rows, CHECK constraints, UNIQUE constraints, and existing FKs
            $this->rollbackSqliteFieldsTable();
            $this->rollbackSqliteFarmsTable();
        } else {
            Schema::table('fields', function (Blueprint $table): void {
                $table->dropIndex('idx_fields_crop_variety');
                if (Schema::hasColumn('fields', 'variety_id')) {
                    $table->dropForeign('fk_fields_variety_id');
                    $table->dropIndex('idx_fields_variety_id');
                    $table->dropColumn('variety_id');
                }
                if (Schema::hasColumn('fields', 'crop_id')) {
                    $table->dropForeign('fk_fields_crop_id');
                    $table->dropIndex('idx_fields_crop_id');
                    $table->dropColumn('crop_id');
                }
            });

            Schema::table('farms', function (Blueprint $table): void {
                $table->dropIndex('idx_farms_gov_dist');
                if (Schema::hasColumn('farms', 'district_id')) {
                    $table->dropForeign('fk_farms_district_id');
                    $table->dropIndex('idx_farms_district_id');
                    $table->dropColumn('district_id');
                }
                if (Schema::hasColumn('farms', 'governorate_id')) {
                    $table->dropForeign('fk_farms_governorate_id');
                    $table->dropIndex('idx_farms_governorate_id');
                    $table->dropColumn('governorate_id');
                }
            });
        }

        Schema::table('crop_varieties', function (Blueprint $table): void {
            $table->dropUnique('uq_crop_varieties_crop_variety');
            $table->dropIndex('idx_crop_varieties_crop_id');
        });

        Schema::table('crops', function (Blueprint $table): void {
            $table->dropIndex('idx_crops_category_id');
        });

        Schema::table('districts', function (Blueprint $table): void {
            $table->dropUnique('uq_districts_gov_district');
            $table->dropIndex('idx_districts_governorate_id');
        });
    }

    private function rollbackSqliteFieldsTable(): void
    {
        if (! Schema::hasColumn('fields', 'crop_id') && ! Schema::hasColumn('fields', 'variety_id')) {
            return;
        }

        DB::statement('PRAGMA foreign_keys = OFF');
        try {
            DB::unprepared(<<<'SQL'
CREATE TABLE __rollback_fields (
    field_id INTEGER PRIMARY KEY AUTOINCREMENT,
    farm_id INTEGER NOT NULL,
    field_name TEXT NOT NULL,
    area_value REAL CHECK (area_value IS NULL OR area_value > 0),
    area_unit TEXT CHECK (area_unit IS NULL OR area_unit IN ('m2', 'hectare', 'acre')),
    crop_type TEXT,
    notes TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    CONSTRAINT uq_field_name_per_farm UNIQUE (farm_id, field_name),
    CONSTRAINT chk_field_area_pair CHECK (
        (area_value IS NULL AND area_unit IS NULL)
        OR (area_value IS NOT NULL AND area_unit IS NOT NULL)
    ),
    FOREIGN KEY (farm_id) REFERENCES farms(farm_id) ON DELETE RESTRICT ON UPDATE CASCADE
);
INSERT INTO __rollback_fields (field_id, farm_id, field_name, area_value, area_unit, crop_type, notes, created_at, updated_at)
SELECT field_id, farm_id, field_name, area_value, area_unit, crop_type, notes, created_at, updated_at FROM fields;
DROP TABLE fields;
ALTER TABLE __rollback_fields RENAME TO fields;
SQL);
        } finally {
            DB::statement('PRAGMA foreign_keys = ON');
        }
    }

    private function rollbackSqliteFarmsTable(): void
    {
        if (! Schema::hasColumn('farms', 'governorate_id') && ! Schema::hasColumn('farms', 'district_id')) {
            return;
        }

        DB::statement('PRAGMA foreign_keys = OFF');
        try {
            DB::unprepared(<<<'SQL'
CREATE TABLE __rollback_farms (
    farm_id INTEGER PRIMARY KEY AUTOINCREMENT,
    farmer_id INTEGER NOT NULL,
    farm_name TEXT NOT NULL,
    governorate TEXT NOT NULL,
    district TEXT NOT NULL,
    address TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    image_url varchar,
    FOREIGN KEY (farmer_id) REFERENCES farmers(farmer_id) ON DELETE RESTRICT ON UPDATE CASCADE
);
INSERT INTO __rollback_farms (farm_id, farmer_id, farm_name, governorate, district, address, created_at, updated_at, image_url)
SELECT farm_id, farmer_id, farm_name, governorate, district, address, created_at, updated_at, image_url FROM farms;
DROP TABLE farms;
ALTER TABLE __rollback_farms RENAME TO farms;
CREATE INDEX IF NOT EXISTS idx_farms_farmer_id ON farms(farmer_id);
SQL);
        } finally {
            DB::statement('PRAGMA foreign_keys = ON');
        }
    }

    private function backfillExistingFarms(): void
    {
        $farms = DB::table('farms')
            ->whereNull('governorate_id')
            ->orWhereNull('district_id')
            ->get(['farm_id', 'governorate', 'district', 'governorate_id', 'district_id']);

        if ($farms->isEmpty()) {
            return;
        }

        $governorates = DB::table('governorates')->get(['governorate_id', 'code', 'name_ar', 'name_en']);
        $districts = DB::table('districts')->get(['district_id', 'governorate_id', 'code', 'name_ar', 'name_en']);

        foreach ($farms as $farm) {
            $govId = $farm->governorate_id;
            if ($govId === null && is_string($farm->governorate) && trim($farm->governorate) !== '') {
                $needle = mb_strtolower(trim($farm->governorate));
                $matches = $governorates->filter(function ($g) use ($needle): bool {
                    return mb_strtolower(trim((string) $g->code)) === $needle
                        || mb_strtolower(trim((string) $g->name_ar)) === $needle
                        || mb_strtolower(trim((string) $g->name_en)) === $needle;
                });
                if ($matches->count() === 1) {
                    $govId = (int) $matches->first()->governorate_id;
                }
            }

            $distId = $farm->district_id;
            if ($govId !== null && $distId === null && is_string($farm->district) && trim($farm->district) !== '') {
                $raw = mb_strtolower(trim($farm->district));
                $strippedAr = trim((string) preg_replace('/^مديرية\s+/u', '', $raw));
                $strippedEn = trim((string) preg_replace('/\s+district$/iu', '', $raw));

                $matches = $districts
                    ->where('governorate_id', $govId)
                    ->filter(function ($d) use ($raw, $strippedAr, $strippedEn): bool {
                        $code = mb_strtolower(trim((string) $d->code));
                        $ar = mb_strtolower(trim((string) $d->name_ar));
                        $en = mb_strtolower(trim((string) $d->name_en));
                        $arCore = trim((string) preg_replace('/^مديرية\s+/u', '', $ar));
                        $enCore = trim((string) preg_replace('/\s+district$/iu', '', $en));

                        return $code === $raw
                            || $ar === $raw
                            || $en === $raw
                            || ($strippedAr !== '' && $arCore === $strippedAr)
                            || ($strippedEn !== '' && $enCore === $strippedEn);
                    });

                if ($matches->count() === 1) {
                    $distId = (int) $matches->first()->district_id;
                }
            }

            $updates = [];
            if ($govId !== null && $farm->governorate_id === null) {
                $updates['governorate_id'] = $govId;
            }
            if ($distId !== null && $farm->district_id === null) {
                $updates['district_id'] = $distId;
            }
            if ($updates !== []) {
                DB::table('farms')->where('farm_id', $farm->farm_id)->update($updates);
            }
        }
    }

    private function backfillExistingFields(): void
    {
        $fields = DB::table('fields')
            ->whereNull('crop_id')
            ->whereNotNull('crop_type')
            ->get(['field_id', 'crop_type', 'crop_id', 'variety_id']);

        if ($fields->isEmpty()) {
            return;
        }

        $crops = DB::table('crops')->get(['crop_id', 'code', 'name_ar', 'name_en']);
        $varieties = DB::table('crop_varieties')->get(['variety_id', 'crop_id', 'code', 'name_ar', 'name_en']);

        foreach ($fields as $field) {
            $needle = mb_strtolower(trim((string) $field->crop_type));
            if ($needle === '') {
                continue;
            }

            $varMatches = $varieties->filter(function ($v) use ($needle): bool {
                return mb_strtolower(trim((string) $v->code)) === $needle
                    || mb_strtolower(trim((string) $v->name_ar)) === $needle
                    || mb_strtolower(trim((string) $v->name_en)) === $needle;
            });

            if ($varMatches->count() === 1) {
                $matched = $varMatches->first();
                DB::table('fields')->where('field_id', $field->field_id)->update([
                    'crop_id' => (int) $matched->crop_id,
                    'variety_id' => (int) $matched->variety_id,
                ]);
                continue;
            }

            $cropMatches = $crops->filter(function ($c) use ($needle): bool {
                return mb_strtolower(trim((string) $c->code)) === $needle
                    || mb_strtolower(trim((string) $c->name_ar)) === $needle
                    || mb_strtolower(trim((string) $c->name_en)) === $needle;
            });

            if ($cropMatches->count() === 1) {
                DB::table('fields')->where('field_id', $field->field_id)->update([
                    'crop_id' => (int) $cropMatches->first()->crop_id,
                ]);
            }
        }
    }

    private function createSqliteIntegrityTriggers(): void
    {
        DB::unprepared(<<<'SQL'
CREATE TRIGGER IF NOT EXISTS trg_farms_geo_hierarchy_insert
BEFORE INSERT ON farms
FOR EACH ROW
WHEN NEW.district_id IS NOT NULL AND (
    NEW.governorate_id IS NULL
    OR NOT EXISTS (
        SELECT 1 FROM districts d
        WHERE d.district_id = NEW.district_id
          AND d.governorate_id = NEW.governorate_id
    )
)
BEGIN
    SELECT RAISE(ABORT, 'Farm district_id must belong to farm governorate_id.');
END;

CREATE TRIGGER IF NOT EXISTS trg_farms_geo_hierarchy_update
BEFORE UPDATE OF governorate_id, district_id ON farms
FOR EACH ROW
WHEN NEW.district_id IS NOT NULL AND (
    NEW.governorate_id IS NULL
    OR NOT EXISTS (
        SELECT 1 FROM districts d
        WHERE d.district_id = NEW.district_id
          AND d.governorate_id = NEW.governorate_id
    )
)
BEGIN
    SELECT RAISE(ABORT, 'Farm district_id must belong to farm governorate_id.');
END;

CREATE TRIGGER IF NOT EXISTS trg_districts_gov_consistency_update
BEFORE UPDATE OF governorate_id ON districts
FOR EACH ROW
WHEN NEW.governorate_id != OLD.governorate_id AND EXISTS (
    SELECT 1 FROM farms f
    WHERE f.district_id = OLD.district_id
      AND f.governorate_id != NEW.governorate_id
)
BEGIN
    SELECT RAISE(ABORT, 'Cannot reassign district governorate while referenced by farms.');
END;

CREATE TRIGGER IF NOT EXISTS trg_fields_crop_hierarchy_insert
BEFORE INSERT ON fields
FOR EACH ROW
WHEN NEW.variety_id IS NOT NULL AND (
    NEW.crop_id IS NULL
    OR NOT EXISTS (
        SELECT 1 FROM crop_varieties v
        WHERE v.variety_id = NEW.variety_id
          AND v.crop_id = NEW.crop_id
    )
)
BEGIN
    SELECT RAISE(ABORT, 'Field variety_id must belong to field crop_id.');
END;

CREATE TRIGGER IF NOT EXISTS trg_fields_crop_hierarchy_update
BEFORE UPDATE OF crop_id, variety_id ON fields
FOR EACH ROW
WHEN NEW.variety_id IS NOT NULL AND (
    NEW.crop_id IS NULL
    OR NOT EXISTS (
        SELECT 1 FROM crop_varieties v
        WHERE v.variety_id = NEW.variety_id
          AND v.crop_id = NEW.crop_id
    )
)
BEGIN
    SELECT RAISE(ABORT, 'Field variety_id must belong to field crop_id.');
END;

CREATE TRIGGER IF NOT EXISTS trg_crop_varieties_crop_consistency_update
BEFORE UPDATE OF crop_id ON crop_varieties
FOR EACH ROW
WHEN NEW.crop_id != OLD.crop_id AND EXISTS (
    SELECT 1 FROM fields f
    WHERE f.variety_id = OLD.variety_id
      AND f.crop_id != NEW.crop_id
)
BEGIN
    SELECT RAISE(ABORT, 'Cannot reassign variety crop while referenced by fields.');
END;
SQL);
    }
};
