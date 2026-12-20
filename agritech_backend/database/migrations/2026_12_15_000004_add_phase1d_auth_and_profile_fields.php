<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            if (! Schema::hasColumn('users', 'email_verified_at')) {
                $table->timestamp('email_verified_at')->nullable()->after('email');
            }
            if (! Schema::hasColumn('users', 'preferred_language')) {
                $table->string('preferred_language', 10)->default('ar')->after('account_status');
            }
            if (! Schema::hasColumn('users', 'notifications_enabled')) {
                $table->boolean('notifications_enabled')->default(true)->after('preferred_language');
            }
            if (! Schema::hasColumn('users', 'avatar_url')) {
                $table->string('avatar_url', 500)->nullable()->after('notifications_enabled');
            }
            if (! Schema::hasColumn('users', 'deleted_at')) {
                $table->softDeletes();
            }
        });

        Schema::table('farmers', function (Blueprint $table): void {
            if (! Schema::hasColumn('farmers', 'governorate')) {
                $table->string('governorate', 120)->nullable()->after('full_name');
            }
            if (! Schema::hasColumn('farmers', 'district')) {
                $table->string('district', 120)->nullable()->after('governorate');
            }
            if (! Schema::hasColumn('farmers', 'avatar_url')) {
                $table->string('avatar_url', 500)->nullable()->after('district');
            }
        });

        if (! Schema::hasTable('email_verification_codes')) {
            Schema::create('email_verification_codes', function (Blueprint $table): void {
                $table->string('email')->primary();
                $table->string('code_hash');
                $table->timestamp('expires_at');
                $table->timestamp('created_at')->nullable();
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('email_verification_codes');

        Schema::table('farmers', function (Blueprint $table): void {
            $cols = array_filter(
                ['governorate', 'district', 'avatar_url'],
                fn (string $c): bool => Schema::hasColumn('farmers', $c)
            );
            if ($cols !== []) {
                $table->dropColumn($cols);
            }
        });

        Schema::table('users', function (Blueprint $table): void {
            $cols = array_filter(
                ['email_verified_at', 'preferred_language', 'notifications_enabled', 'avatar_url', 'deleted_at'],
                fn (string $c): bool => Schema::hasColumn('users', $c)
            );
            if ($cols !== []) {
                $table->dropColumn($cols);
            }
        });
    }
};
