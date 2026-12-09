<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE users (
                user_id INTEGER PRIMARY KEY AUTOINCREMENT,

                username TEXT NOT NULL UNIQUE,

                first_name TEXT NOT NULL,
                last_name TEXT NOT NULL,

                email TEXT COLLATE NOCASE NOT NULL UNIQUE,

                password_hash TEXT NOT NULL,

                phone TEXT NOT NULL UNIQUE,

                role TEXT NOT NULL DEFAULT 'farmer'
                    CHECK(role IN ('admin', 'farmer', 'buyer')),

                account_status TEXT NOT NULL DEFAULT 'active'
                    CHECK(account_status IN ('active', 'suspended', 'deactivated')),

                registration_date TEXT NOT NULL DEFAULT (datetime('now')),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now'))
            )
        ");

        Schema::create('password_reset_tokens', function ($table) {
            $table->string('email')->primary();
            $table->string('token');
            $table->timestamp('created_at')->nullable();
        });

        Schema::create('sessions', function ($table) {
            $table->string('id')->primary();
            $table->unsignedBigInteger('user_id')->nullable()->index();
            $table->string('ip_address', 45)->nullable();
            $table->text('user_agent')->nullable();
            $table->longText('payload');
            $table->integer('last_activity')->index();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sessions');
        Schema::dropIfExists('password_reset_tokens');
        Schema::dropIfExists('users');
    }
};