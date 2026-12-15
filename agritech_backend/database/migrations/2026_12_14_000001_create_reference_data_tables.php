<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('governorates')) {
            Schema::create('governorates', function (Blueprint $table): void {
                $table->id('governorate_id');
                $table->string('code', 64)->unique();
                $table->string('name_ar', 120);
                $table->string('name_en', 120);
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('districts')) {
            Schema::create('districts', function (Blueprint $table): void {
                $table->id('district_id');
                $table->foreignId('governorate_id')
                    ->constrained('governorates', 'governorate_id')
                    ->cascadeOnDelete();
                $table->string('code', 64)->unique();
                $table->string('name_ar', 120);
                $table->string('name_en', 120);
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('crop_categories')) {
            Schema::create('crop_categories', function (Blueprint $table): void {
                $table->id('category_id');
                $table->string('code', 64)->unique();
                $table->string('name_ar', 120);
                $table->string('name_en', 120);
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('crops')) {
            Schema::create('crops', function (Blueprint $table): void {
                $table->id('crop_id');
                $table->foreignId('category_id')
                    ->constrained('crop_categories', 'category_id')
                    ->cascadeOnDelete();
                $table->string('code', 64)->unique();
                $table->string('name_ar', 120);
                $table->string('name_en', 120);
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('crop_varieties')) {
            Schema::create('crop_varieties', function (Blueprint $table): void {
                $table->id('variety_id');
                $table->foreignId('crop_id')
                    ->constrained('crops', 'crop_id')
                    ->cascadeOnDelete();
                $table->string('code', 64)->unique();
                $table->string('name_ar', 120);
                $table->string('name_en', 120);
                $table->boolean('is_active')->default(true)->index();
                $table->unsignedInteger('sort_order')->default(0);
                $table->timestamps();
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('crop_varieties');
        Schema::dropIfExists('crops');
        Schema::dropIfExists('crop_categories');
        Schema::dropIfExists('districts');
        Schema::dropIfExists('governorates');
    }
};
