<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE support_tickets (
                ticket_id INTEGER PRIMARY KEY AUTOINCREMENT,

                user_id INTEGER NOT NULL,

                issue_type TEXT NOT NULL
                    CHECK (
                        issue_type IN (
                            'technical',
                            'account',
                            'sensor',
                            'farm_management',
                            'marketplace',
                            'product',
                            'reservation_order',
                            'other'
                        )
                    ),

                issue_details TEXT NOT NULL,

                ticket_status TEXT NOT NULL DEFAULT 'open'
                    CHECK (
                        ticket_status IN (
                            'open',
                            'in_progress',
                            'resolved',
                            'closed'
                        )
                    ),

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (user_id)
                    REFERENCES users(user_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_support_tickets_user_created
            ON support_tickets(user_id, created_at)
        ");

        DB::statement("
            CREATE INDEX idx_support_tickets_status_created
            ON support_tickets(ticket_status, created_at)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('support_tickets');
    }
};
