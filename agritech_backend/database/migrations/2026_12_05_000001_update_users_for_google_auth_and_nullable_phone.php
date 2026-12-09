<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Disable automatic wrapping transaction so SQLite PRAGMA foreign_keys
     * can be toggled cleanly around the table rebuild.
     */
    public $withinTransaction = false;

    public function up(): void
    {
        if (DB::getDriverName() !== 'sqlite') {
            throw new RuntimeException('This migration is specifically designed for the AgriTech SQLite database.');
        }

        DB::statement('PRAGMA foreign_keys = OFF');

        try {
            DB::beginTransaction();

            DB::statement("
                CREATE TABLE users_new (
                    user_id INTEGER PRIMARY KEY AUTOINCREMENT,

                    username TEXT NOT NULL UNIQUE,

                    first_name TEXT NOT NULL,
                    last_name TEXT NOT NULL,

                    email TEXT COLLATE NOCASE NOT NULL UNIQUE,

                    password_hash TEXT NULL,

                    phone TEXT NULL UNIQUE,

                    firebase_uid TEXT NULL UNIQUE,

                    role TEXT NOT NULL DEFAULT 'farmer'
                        CHECK(role IN ('admin', 'farmer', 'buyer')),

                    account_status TEXT NOT NULL DEFAULT 'active'
                        CHECK(account_status IN ('active', 'suspended', 'deactivated')),

                    registration_date TEXT NOT NULL DEFAULT (datetime('now')),

                    created_at TEXT NOT NULL DEFAULT (datetime('now')),
                    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
                )
            ");

            DB::statement('
                INSERT INTO users_new (
                    user_id,
                    username,
                    first_name,
                    last_name,
                    email,
                    password_hash,
                    phone,
                    firebase_uid,
                    role,
                    account_status,
                    registration_date,
                    created_at,
                    updated_at
                )
                SELECT
                    user_id,
                    username,
                    first_name,
                    last_name,
                    email,
                    password_hash,
                    phone,
                    NULL,
                    role,
                    account_status,
                    registration_date,
                    created_at,
                    updated_at
                FROM users
            ');

            DB::statement('DROP TABLE users');
            DB::statement('ALTER TABLE users_new RENAME TO users');

            DB::commit();
        } catch (Throwable $e) {
            if (DB::transactionLevel() > 0) {
                DB::rollBack();
            }

            throw $e;
        } finally {
            DB::statement('PRAGMA foreign_keys = ON');
        }

        $violations = DB::select('PRAGMA foreign_key_check');
        if ($violations !== []) {
            throw new RuntimeException('SQLite foreign key integrity check failed after rebuilding users table.');
        }
    }

    public function down(): void
    {
        if (DB::getDriverName() !== 'sqlite') {
            throw new RuntimeException('This migration is specifically designed for the AgriTech SQLite database.');
        }

        $nullCount = (int) DB::table('users')
            ->whereNull('phone')
            ->orWhereNull('password_hash')
            ->count();

        if ($nullCount > 0) {
            throw new RuntimeException('Cannot roll back users migration while records exist with NULL phone or NULL password_hash.');
        }

        DB::statement('PRAGMA foreign_keys = OFF');

        try {
            DB::beginTransaction();

            DB::statement("
                CREATE TABLE users_old (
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

            DB::statement('
                INSERT INTO users_old (
                    user_id,
                    username,
                    first_name,
                    last_name,
                    email,
                    password_hash,
                    phone,
                    role,
                    account_status,
                    registration_date,
                    created_at,
                    updated_at
                )
                SELECT
                    user_id,
                    username,
                    first_name,
                    last_name,
                    email,
                    password_hash,
                    phone,
                    role,
                    account_status,
                    registration_date,
                    created_at,
                    updated_at
                FROM users
            ');

            DB::statement('DROP TABLE users');
            DB::statement('ALTER TABLE users_old RENAME TO users');

            DB::commit();
        } catch (Throwable $e) {
            if (DB::transactionLevel() > 0) {
                DB::rollBack();
            }

            throw $e;
        } finally {
            DB::statement('PRAGMA foreign_keys = ON');
        }

        $violations = DB::select('PRAGMA foreign_key_check');
        if ($violations !== []) {
            throw new RuntimeException('SQLite foreign key integrity check failed after rolling back users table.');
        }
    }
};
