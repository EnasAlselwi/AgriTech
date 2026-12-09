<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE carts (
                cart_id INTEGER PRIMARY KEY AUTOINCREMENT,

                buyer_id INTEGER NOT NULL UNIQUE,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (buyer_id)
                    REFERENCES buyers(buyer_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('carts');
    }
};