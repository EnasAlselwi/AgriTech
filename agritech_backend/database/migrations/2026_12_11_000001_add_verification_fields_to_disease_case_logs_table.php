<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('disease_case_logs', function (Blueprint $table): void {
            $table->string('verification_status')->default('pending')->after('model_version');
            $table->unsignedBigInteger('verified_by')->nullable()->after('verification_status');
            $table->timestamp('verified_at')->nullable()->after('verified_by');
            $table->text('verification_note')->nullable()->after('verified_at');
        });
    }

    public function down(): void
    {
        Schema::table('disease_case_logs', function (Blueprint $table): void {
            $table->dropColumn([
                'verification_status',
                'verified_by',
                'verified_at',
                'verification_note',
            ]);
        });
    }
};
