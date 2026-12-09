<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE buyers (
                buyer_id INTEGER PRIMARY KEY AUTOINCREMENT,

                user_id INTEGER NOT NULL UNIQUE,

                buyer_name TEXT NOT NULL,

                profile_status TEXT NOT NULL DEFAULT 'incomplete'
                    CHECK (
                        profile_status IN ('incomplete', 'complete')
                    ),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (user_id)
                    REFERENCES users(user_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('buyers');
    }
};
