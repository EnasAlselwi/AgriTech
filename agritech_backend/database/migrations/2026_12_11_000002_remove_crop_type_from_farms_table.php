<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasColumn('farms', 'crop_type')) {
            Schema::table('farms', function (Blueprint $table): void {
                $table->dropColumn('crop_type');
            });
        }
    }

    public function down(): void
    {
        if (! Schema::hasColumn('farms', 'crop_type')) {
            Schema::table('farms', function (Blueprint $table): void {
                $table->string('crop_type')->nullable()->after('address');
            });
        }
    }
};
