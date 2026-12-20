<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('disease_case_logs', function (Blueprint $table) {
            $table->float('gatekeeper_score')->nullable()->after('confidence_score');
            $table->text('probabilities_json')->nullable()->after('model_version');
        });
    }

    public function down(): void
    {
        Schema::table('disease_case_logs', function (Blueprint $table) {
            $table->dropColumn(['gatekeeper_score', 'probabilities_json']);
        });
    }
};
