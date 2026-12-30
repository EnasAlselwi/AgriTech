<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Safe additive AgriTech v1.6 migration.
 *
 * Preserves existing Laravel topology (farms -> fields -> sensors, device-level
 * device_keys) and preserves all existing sensor readings, agricultural rules,
 * and historical recommendations without dropping or recreating tables.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('agricultural_sources')) {
            Schema::create('agricultural_sources', function (Blueprint $table): void {
                $table->string('source_code', 80)->primary();
                $table->text('source_title');
                $table->text('authors')->nullable();
                $table->integer('publication_year')->nullable();
                $table->text('publisher_or_journal')->nullable();
                $table->text('volume_issue_pages')->nullable();
                $table->string('doi', 160)->nullable();
                $table->text('source_url');
                $table->string('source_type', 80);
                $table->text('geographic_scope')->nullable();
                $table->text('notes')->nullable();
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('sensor_measurement_specs')) {
            Schema::create('sensor_measurement_specs', function (Blueprint $table): void {
                $table->id('spec_id');
                $table->string('hardware_model', 120);
                $table->string('metric_type', 80);
                $table->float('minimum_value')->nullable();
                $table->float('maximum_value')->nullable();
                $table->string('unit', 40);
                $table->text('typical_accuracy')->nullable();
                $table->text('maximum_accuracy')->nullable();
                $table->string('resolution', 80)->nullable();
                $table->float('minimum_sampling_interval_seconds')->nullable();
                $table->string('source_code', 80);
                $table->text('applicability_notes')->nullable();
                $table->unique(['hardware_model', 'metric_type'], 'uq_sensor_spec_model_metric');
                $table->foreign('source_code')
                    ->references('source_code')
                    ->on('agricultural_sources')
                    ->restrictOnDelete()
                    ->cascadeOnUpdate();
            });
        }

        if (! Schema::hasTable('agricultural_reference_data')) {
            Schema::create('agricultural_reference_data', function (Blueprint $table): void {
                $table->id('reference_data_id');
                $table->string('ref_key', 190)->nullable()->unique('uq_agri_ref_data_key');
                $table->string('source_code', 80);
                $table->text('source_title');
                $table->text('source_authors')->nullable();
                $table->integer('publication_year')->nullable();
                $table->string('doi', 160)->nullable();
                $table->text('source_url');
                $table->text('source_page')->nullable();
                $table->string('crop_type', 120);
                $table->string('cultivar', 120)->nullable();
                $table->string('country', 120)->nullable();
                $table->string('governorate', 120)->nullable();
                $table->string('district', 120)->nullable();
                $table->string('metric_code', 80);
                $table->text('metric_name');
                $table->float('min_value')->nullable();
                $table->float('max_value')->nullable();
                $table->text('value_text')->nullable();
                $table->string('unit', 64)->nullable();
                $table->integer('sample_count')->nullable();
                $table->string('sample_period', 120)->nullable();
                $table->string('data_class', 80);
                $table->text('interpretation_note')->nullable();
                $table->float('location_latitude')->nullable();
                $table->float('location_longitude')->nullable();
                $table->float('altitude_m')->nullable();
                $table->float('sample_depth_cm')->nullable();
                $table->text('sample_method')->nullable();
                $table->text('sample_design')->nullable();
                $table->timestamp('created_at')->useCurrent();

                $table->index('metric_code', 'idx_agri_reference_metric');
                $table->index('source_code', 'idx_agri_reference_source');
            });
        }

        if (! Schema::hasTable('farm_soil_profiles')) {
            Schema::create('farm_soil_profiles', function (Blueprint $table): void {
                $table->id('soil_profile_id');
                $table->unsignedBigInteger('farm_id');
                $table->string('profile_name', 160);
                $table->string('governorate', 120)->nullable();
                $table->string('district', 120)->nullable();
                $table->string('soil_texture', 120)->nullable();
                $table->float('sample_depth_top_cm')->nullable();
                $table->float('sample_depth_bottom_cm')->nullable();
                $table->float('bulk_density_g_cm3')->nullable();
                $table->float('field_capacity_vwc_fraction')->nullable();
                $table->text('field_capacity_method')->nullable();
                $table->float('field_capacity_pressure_kpa')->nullable();
                $table->float('permanent_wilting_vwc_fraction')->nullable();
                $table->text('permanent_wilting_method')->nullable();
                $table->float('permanent_wilting_pressure_kpa')->nullable();
                $table->text('lab_name')->nullable();
                $table->text('lab_report_reference')->nullable();
                $table->string('sample_date', 40)->nullable();
                $table->string('validation_status', 32)->default('draft');
                $table->string('validated_by', 160)->nullable();
                $table->timestamp('validated_at')->nullable();
                $table->text('notes')->nullable();
                $table->timestamps();

                $table->index(['farm_id', 'validation_status'], 'idx_farm_soil_profiles_farm');
                $table->foreign('farm_id')
                    ->references('farm_id')
                    ->on('farms')
                    ->cascadeOnDelete()
                    ->cascadeOnUpdate();
            });
        }

        if (! Schema::hasTable('soil_sensor_calibrations')) {
            Schema::create('soil_sensor_calibrations', function (Blueprint $table): void {
                $table->id('calibration_id');
                $table->unsignedBigInteger('sensor_id');
                $table->unsignedBigInteger('soil_profile_id')->nullable();
                $table->integer('dry_raw_value')->nullable();
                $table->integer('wet_raw_value')->nullable();
                $table->text('calibration_method');
                $table->timestamp('calibration_date')->useCurrent();
                $table->boolean('is_validated')->default(false);
                $table->string('calibration_status', 32)->default('draft');
                $table->string('output_type', 32)->default('relative_index');
                $table->string('equation_method', 64)->default('piecewise_linear');
                $table->float('r_squared')->nullable();
                $table->float('rmse')->nullable();
                $table->string('validated_by', 160)->nullable();
                $table->timestamp('validated_at')->nullable();
                $table->float('sensor_installation_depth_cm')->nullable();
                $table->float('soil_temperature_c')->nullable();
                $table->text('calibration_notes')->nullable();
                $table->text('notes')->nullable();
                $table->timestamps();

                $table->index('sensor_id', 'idx_soil_calibrations_sensor_id');
                $table->foreign('sensor_id')
                    ->references('sensor_id')
                    ->on('sensors')
                    ->cascadeOnDelete()
                    ->cascadeOnUpdate();
                $table->foreign('soil_profile_id')
                    ->references('soil_profile_id')
                    ->on('farm_soil_profiles')
                    ->nullOnDelete()
                    ->cascadeOnUpdate();
            });
        }

        if (! Schema::hasTable('soil_sensor_calibration_points')) {
            Schema::create('soil_sensor_calibration_points', function (Blueprint $table): void {
                $table->id('calibration_point_id');
                $table->unsignedBigInteger('calibration_id');
                $table->integer('point_order');
                $table->integer('raw_adc');
                $table->float('reference_vwc_fraction');
                $table->integer('replicate_count')->default(1);
                $table->text('reference_method');
                $table->string('measured_at', 40)->nullable();
                $table->text('notes')->nullable();

                $table->unique(['calibration_id', 'point_order'], 'uq_cal_point_order');
                $table->unique(['calibration_id', 'raw_adc'], 'uq_cal_point_adc');
                $table->index(['calibration_id', 'point_order'], 'idx_calibration_points_curve');
                $table->foreign('calibration_id')
                    ->references('calibration_id')
                    ->on('soil_sensor_calibrations')
                    ->cascadeOnDelete()
                    ->cascadeOnUpdate();
            });
        }

        // Extend agricultural_rules (preserving existing rows & columns; NO reference_id column).
        Schema::table('agricultural_rules', function (Blueprint $table): void {
            if (! Schema::hasColumn('agricultural_rules', 'rule_code')) {
                $table->string('rule_code', 80)->nullable()->unique('uq_agri_rules_code');
            }
            if (! Schema::hasColumn('agricultural_rules', 'unit')) {
                $table->string('unit', 32)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'severity')) {
                $table->string('severity', 24)->default('warning');
            }
            if (! Schema::hasColumn('agricultural_rules', 'operator')) {
                $table->string('operator', 24)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'crop_type')) {
                $table->string('crop_type', 120)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'region_scope')) {
                $table->text('region_scope')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'growth_stage')) {
                $table->string('growth_stage', 120)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'validation_status')) {
                $table->string('validation_status', 64)->default('needs_review');
            }
            if (! Schema::hasColumn('agricultural_rules', 'evidence_level')) {
                $table->string('evidence_level', 80)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'metric_definition')) {
                $table->text('metric_definition')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_code')) {
                $table->string('source_code', 80)->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_title')) {
                $table->text('source_title')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_authors')) {
                $table->text('source_authors')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_year')) {
                $table->integer('source_year')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_url')) {
                $table->text('source_url')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'source_page')) {
                $table->text('source_page')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'applicability_notes')) {
                $table->text('applicability_notes')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'aggregation_method')) {
                $table->string('aggregation_method', 32)->default('instant');
            }
            if (! Schema::hasColumn('agricultural_rules', 'aggregation_window_minutes')) {
                $table->integer('aggregation_window_minutes')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'min_sample_count')) {
                $table->integer('min_sample_count')->nullable();
            }
            if (! Schema::hasColumn('agricultural_rules', 'requires_soil_profile')) {
                $table->boolean('requires_soil_profile')->default(false);
            }
            if (! Schema::hasColumn('agricultural_rules', 'requires_validated_calibration')) {
                $table->boolean('requires_validated_calibration')->default(false);
            }
            if (! Schema::hasColumn('agricultural_rules', 'priority')) {
                $table->integer('priority')->default(100);
            }
            if (! Schema::hasColumn('agricultural_rules', 'recommendation_type')) {
                $table->string('recommendation_type', 48)->default('advisory');
            }
        });

        // Extend sensor_readings (preserving existing rows & columns; NO rule_id column).
        Schema::table('sensor_readings', function (Blueprint $table): void {
            if (! Schema::hasColumn('sensor_readings', 'calibration_id')) {
                $table->unsignedBigInteger('calibration_id')->nullable();
            }
            if (! Schema::hasColumn('sensor_readings', 'soil_profile_id')) {
                $table->unsignedBigInteger('soil_profile_id')->nullable();
            }
            if (! Schema::hasColumn('sensor_readings', 'soil_moisture_vwc_fraction')) {
                $table->float('soil_moisture_vwc_fraction')->nullable();
            }
            if (! Schema::hasColumn('sensor_readings', 'soil_moisture_depletion_percent')) {
                $table->float('soil_moisture_depletion_percent')->nullable();
            }
            if (! Schema::hasColumn('sensor_readings', 'data_quality_status')) {
                $table->string('data_quality_status', 24)->default('unchecked');
            }
            if (! Schema::hasColumn('sensor_readings', 'data_quality_notes')) {
                $table->text('data_quality_notes')->nullable();
            }
            if (! Schema::hasColumn('sensor_readings', 'firmware_version')) {
                $table->string('firmware_version', 64)->nullable();
            }
        });

        if (DB::getDriverName() === 'sqlite') {
            DB::statement('CREATE INDEX IF NOT EXISTS idx_sensor_readings_profile_time ON sensor_readings(soil_profile_id, reading_timestamp)');
        }

        // Extend agricultural_recommendations with distinct diagnosis & auditable evaluation window.
        Schema::table('agricultural_recommendations', function (Blueprint $table): void {
            if (! Schema::hasColumn('agricultural_recommendations', 'diagnosis_text')) {
                $table->text('diagnosis_text')->nullable();
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'evaluation_value')) {
                $table->float('evaluation_value')->nullable();
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'evaluation_unit')) {
                $table->string('evaluation_unit', 32)->nullable();
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'evaluation_window_start')) {
                $table->string('evaluation_window_start', 40)->nullable();
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'evaluation_window_end')) {
                $table->string('evaluation_window_end', 40)->nullable();
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'context_notes')) {
                $table->text('context_notes')->nullable();
            }
        });

        // Create v1.6 read views (SQLite-safe drop/recreate).
        if (DB::getDriverName() === 'sqlite') {
            DB::statement('DROP VIEW IF EXISTS v_executable_agricultural_rules');
            DB::statement("
                CREATE VIEW v_executable_agricultural_rules AS
                SELECT * FROM agricultural_rules
                WHERE is_active = 1 AND validation_status = 'approved'
            ");

            DB::statement('DROP VIEW IF EXISTS v_published_agricultural_reference_data');
            DB::statement("
                CREATE VIEW v_published_agricultural_reference_data AS
                SELECT * FROM agricultural_reference_data
                WHERE data_class IN (
                    'observed_study_range',
                    'published_guideline',
                    'published_methodological_evidence',
                    'published_location_observation',
                    'published_summary_range'
                )
            ");
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() === 'sqlite') {
            DB::statement('DROP VIEW IF EXISTS v_executable_agricultural_rules');
            DB::statement('DROP VIEW IF EXISTS v_published_agricultural_reference_data');
            DB::statement('DROP INDEX IF EXISTS idx_sensor_readings_profile_time');
        }

        $recCols = array_values(array_filter(
            ['diagnosis_text', 'evaluation_value', 'evaluation_unit', 'evaluation_window_start', 'evaluation_window_end', 'context_notes'],
            fn (string $c): bool => Schema::hasColumn('agricultural_recommendations', $c)
        ));
        if ($recCols !== []) {
            Schema::table('agricultural_recommendations', fn (Blueprint $t) => $t->dropColumn($recCols));
        }

        $readCols = array_values(array_filter(
            ['calibration_id', 'soil_profile_id', 'soil_moisture_vwc_fraction', 'soil_moisture_depletion_percent', 'data_quality_status', 'data_quality_notes', 'firmware_version'],
            fn (string $c): bool => Schema::hasColumn('sensor_readings', $c)
        ));
        if ($readCols !== []) {
            Schema::table('sensor_readings', fn (Blueprint $t) => $t->dropColumn($readCols));
        }

        $ruleCols = array_values(array_filter(
            [
                'rule_code', 'unit', 'severity', 'operator', 'crop_type', 'region_scope', 'growth_stage',
                'validation_status', 'evidence_level', 'metric_definition', 'source_code', 'source_title',
                'source_authors', 'source_year', 'source_url', 'source_page', 'applicability_notes',
                'aggregation_method', 'aggregation_window_minutes', 'min_sample_count',
                'requires_soil_profile', 'requires_validated_calibration', 'priority', 'recommendation_type',
            ],
            fn (string $c): bool => Schema::hasColumn('agricultural_rules', $c)
        ));
        if ($ruleCols !== []) {
            Schema::table('agricultural_rules', fn (Blueprint $t) => $t->dropColumn($ruleCols));
        }

        Schema::dropIfExists('soil_sensor_calibration_points');
        Schema::dropIfExists('soil_sensor_calibrations');
        Schema::dropIfExists('farm_soil_profiles');
        Schema::dropIfExists('agricultural_reference_data');
        Schema::dropIfExists('sensor_measurement_specs');
        Schema::dropIfExists('agricultural_sources');
    }
};
