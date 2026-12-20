<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('esp32_devices', function (Blueprint $table) {
            $table->timestamp('last_seen_at')->nullable()->after('status');
        });

        Schema::table('agricultural_recommendations', function (Blueprint $table) {
            $table->boolean('is_completed')->default(false)->after('recommended_at');
            $table->timestamp('completed_at')->nullable()->after('is_completed');
        });
    }

    public function down(): void
    {
        Schema::table('esp32_devices', function (Blueprint $table) {
            $table->dropColumn('last_seen_at');
        });

        Schema::table('agricultural_recommendations', function (Blueprint $table) {
            $table->dropColumn(['is_completed', 'completed_at']);
        });
    }
};
