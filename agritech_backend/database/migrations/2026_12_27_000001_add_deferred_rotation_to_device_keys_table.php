<?php

namespace Database\Migrations;

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('device_keys', 'revoke_others_on_first_use')) {
            Schema::table('device_keys', function (Blueprint $table): void {
                $table->boolean('revoke_others_on_first_use')->default(false)->after('revoked');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('device_keys', 'revoke_others_on_first_use')) {
            Schema::table('device_keys', function (Blueprint $table): void {
                $table->dropColumn('revoke_others_on_first_use');
            });
        }
    }
};
