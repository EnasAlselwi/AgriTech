<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('esp32_devices', 'last_seen_at')) {
            Schema::table('esp32_devices', function (Blueprint $table) {
                $table->timestamp('last_seen_at')->nullable()->after('status');
            });
        }

        Schema::table('agricultural_recommendations', function (Blueprint $table) {
            if (! Schema::hasColumn('agricultural_recommendations', 'is_completed')) {
                $table->boolean('is_completed')->default(false)->after('recommended_at');
            }
            if (! Schema::hasColumn('agricultural_recommendations', 'completed_at')) {
                $table->timestamp('completed_at')->nullable()->after('is_completed');
            }
        });
    }

    public function down(): void
    {
        if (Schema::hasColumn('esp32_devices', 'last_seen_at')) {
            Schema::table('esp32_devices', function (Blueprint $table) {
                $table->dropColumn('last_seen_at');
            });
        }

        $recCols = array_values(array_filter(
            ['is_completed', 'completed_at'],
            fn (string $c): bool => Schema::hasColumn('agricultural_recommendations', $c)
        ));
        if ($recCols !== []) {
            Schema::table('agricultural_recommendations', function (Blueprint $table) use ($recCols) {
                $table->dropColumn($recCols);
            });
        }
    }
};
