<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('agricultural_rules', function (Blueprint $table) {
            $table->string('condition_type', 32)->default('within_range')->after('max_threshold');
            $table->boolean('is_active')->default(true)->after('condition_type');
            $table->text('recommendation_template_ar')->nullable()->after('is_active');
        });
    }

    public function down(): void
    {
        Schema::table('agricultural_rules', function (Blueprint $table) {
            $table->dropColumn(['condition_type', 'is_active', 'recommendation_template_ar']);
        });
    }
};
