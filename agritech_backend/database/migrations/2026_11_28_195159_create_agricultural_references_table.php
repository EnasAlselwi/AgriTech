<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE agricultural_references (
                reference_id INTEGER PRIMARY KEY AUTOINCREMENT,

                title TEXT NOT NULL,

                publisher TEXT,

                source_url TEXT,

                publication_year INTEGER
                    CHECK (
                        publication_year IS NULL
                        OR publication_year BETWEEN 1900 AND 2200
                    ),

                reference_type TEXT NOT NULL
                    CHECK (
                        reference_type IN (
                            'disease',
                            'treatment',
                            'general'
                        )
                    ),

                notes TEXT,

                is_active INTEGER NOT NULL DEFAULT 1
                    CHECK (is_active IN (0, 1)),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now'))
            )
        ");

        DB::statement("
            CREATE INDEX idx_agri_refs_type_active
            ON agricultural_references(reference_type, is_active)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('agricultural_references');
    }
};
