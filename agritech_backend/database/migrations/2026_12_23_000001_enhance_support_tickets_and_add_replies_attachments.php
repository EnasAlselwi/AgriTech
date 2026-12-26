<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        $driver = DB::getDriverName();

        if ($driver === 'sqlite') {
            $this->upgradeSupportTicketsSqlite();
        } else {
            Schema::table('support_tickets', function (Blueprint $table): void {
                if (! Schema::hasColumn('support_tickets', 'ticket_number')) {
                    $table->string('ticket_number', 40)->nullable()->unique();
                }
                if (! Schema::hasColumn('support_tickets', 'subject')) {
                    $table->string('subject', 180)->default('');
                }
                if (! Schema::hasColumn('support_tickets', 'preferred_contact')) {
                    $table->string('preferred_contact', 20)->default('email');
                }
                if (! Schema::hasColumn('support_tickets', 'priority')) {
                    $table->string('priority', 20)->default('normal');
                }
                if (! Schema::hasColumn('support_tickets', 'assigned_to')) {
                    $table->unsignedBigInteger('assigned_to')->nullable();
                }
                if (! Schema::hasColumn('support_tickets', 'resolved_at')) {
                    $table->timestamp('resolved_at')->nullable();
                }
            });
        }

        if (! Schema::hasTable('support_replies')) {
            Schema::create('support_replies', function (Blueprint $table): void {
                $table->id();
                $table->unsignedBigInteger('ticket_id');
                $table->unsignedBigInteger('sender_id');
                $table->string('sender_role', 20);
                $table->text('message');
                $table->string('client_event_id', 100)->nullable()->unique();
                $table->string('email_delivery_status', 30)->nullable();
                $table->timestamps();

                $table->foreign('ticket_id')
                    ->references('ticket_id')
                    ->on('support_tickets')
                    ->onDelete('cascade')
                    ->onUpdate('cascade');

                $table->foreign('sender_id')
                    ->references('user_id')
                    ->on('users')
                    ->onDelete('restrict')
                    ->onUpdate('cascade');

                $table->index(['ticket_id', 'created_at'], 'idx_support_replies_ticket_created');
            });

            if ($driver === 'sqlite') {
                // Enforce allowed roles & email delivery statuses via SQLite trigger-safe recreation
                DB::statement('DROP TABLE IF EXISTS support_replies');
                DB::statement("
                    CREATE TABLE support_replies (
                        id INTEGER PRIMARY KEY AUTOINCREMENT,
                        ticket_id INTEGER NOT NULL,
                        sender_id INTEGER NOT NULL,
                        sender_role TEXT NOT NULL
                            CHECK (sender_role IN ('farmer', 'buyer', 'admin')),
                        message TEXT NOT NULL,
                        client_event_id TEXT NULL,
                        email_delivery_status TEXT NULL
                            CHECK (
                                email_delivery_status IS NULL OR email_delivery_status IN (
                                    'not_applicable',
                                    'not_configured',
                                    'queued',
                                    'sent',
                                    'failed'
                                )
                            ),
                        created_at TEXT NOT NULL DEFAULT (datetime('now')),
                        updated_at TEXT NOT NULL DEFAULT (datetime('now')),
                        FOREIGN KEY (ticket_id)
                            REFERENCES support_tickets(ticket_id)
                            ON DELETE CASCADE
                            ON UPDATE CASCADE,
                        FOREIGN KEY (sender_id)
                            REFERENCES users(user_id)
                            ON DELETE RESTRICT
                            ON UPDATE CASCADE
                    )
                ");
                DB::statement('CREATE UNIQUE INDEX support_replies_client_event_id_unique ON support_replies(client_event_id)');
                DB::statement('CREATE INDEX idx_support_replies_ticket_created ON support_replies(ticket_id, created_at)');
            }
        }

        if (! Schema::hasTable('support_attachments')) {
            if ($driver === 'sqlite') {
                DB::statement("
                    CREATE TABLE support_attachments (
                        id INTEGER PRIMARY KEY AUTOINCREMENT,
                        ticket_id INTEGER NOT NULL,
                        uploaded_by INTEGER NOT NULL,
                        file_path TEXT NOT NULL,
                        file_name TEXT NOT NULL,
                        file_type TEXT NOT NULL,
                        file_size INTEGER NOT NULL CHECK (file_size >= 0),
                        created_at TEXT NOT NULL DEFAULT (datetime('now')),
                        FOREIGN KEY (ticket_id)
                            REFERENCES support_tickets(ticket_id)
                            ON DELETE CASCADE
                            ON UPDATE CASCADE,
                        FOREIGN KEY (uploaded_by)
                            REFERENCES users(user_id)
                            ON DELETE RESTRICT
                            ON UPDATE CASCADE
                    )
                ");
                DB::statement('CREATE INDEX idx_support_attachments_ticket_created ON support_attachments(ticket_id, created_at)');
            } else {
                Schema::create('support_attachments', function (Blueprint $table): void {
                    $table->id();
                    $table->unsignedBigInteger('ticket_id');
                    $table->unsignedBigInteger('uploaded_by');
                    $table->string('file_path', 500);
                    $table->string('file_name', 255);
                    $table->string('file_type', 120);
                    $table->unsignedBigInteger('file_size');
                    $table->timestamp('created_at')->useCurrent();

                    $table->foreign('ticket_id')
                        ->references('ticket_id')
                        ->on('support_tickets')
                        ->onDelete('cascade')
                        ->onUpdate('cascade');

                    $table->foreign('uploaded_by')
                        ->references('user_id')
                        ->on('users')
                        ->onDelete('restrict')
                        ->onUpdate('cascade');

                    $table->index(['ticket_id', 'created_at'], 'idx_support_attachments_ticket_created');
                });
            }
        }
    }

    private function upgradeSupportTicketsSqlite(): void
    {
        if (Schema::hasColumn('support_tickets', 'ticket_number')) {
            return;
        }

        DB::statement('PRAGMA foreign_keys = OFF');
        try {
            DB::transaction(function (): void {
                DB::statement("
                    CREATE TABLE support_tickets_new (
                        ticket_id INTEGER PRIMARY KEY AUTOINCREMENT,
                        ticket_number TEXT NULL,
                        user_id INTEGER NOT NULL,
                        issue_type TEXT NOT NULL
                            CHECK (
                                issue_type IN (
                                    'account',
                                    'farmer_profile',
                                    'sensor',
                                    'sensor_readings',
                                    'plant_diagnosis',
                                    'product',
                                    'marketplace',
                                    'general_inquiry',
                                    'complaint_suggestion',
                                    'technical',
                                    'farm_management',
                                    'reservation_order',
                                    'other'
                                )
                            ),
                        subject TEXT NOT NULL DEFAULT '',
                        issue_details TEXT NOT NULL,
                        preferred_contact TEXT NOT NULL DEFAULT 'email'
                            CHECK (preferred_contact IN ('email', 'phone')),
                        ticket_status TEXT NOT NULL DEFAULT 'open'
                            CHECK (
                                ticket_status IN (
                                    'open',
                                    'under_review',
                                    'in_progress',
                                    'waiting_for_farmer',
                                    'resolved',
                                    'closed'
                                )
                            ),
                        priority TEXT NOT NULL DEFAULT 'normal'
                            CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
                        assigned_to INTEGER NULL,
                        client_event_id TEXT NULL,
                        created_at TEXT NOT NULL DEFAULT (datetime('now')),
                        updated_at TEXT NOT NULL DEFAULT (datetime('now')),
                        resolved_at TEXT NULL,
                        FOREIGN KEY (user_id)
                            REFERENCES users(user_id)
                            ON DELETE RESTRICT
                            ON UPDATE CASCADE,
                        FOREIGN KEY (assigned_to)
                            REFERENCES users(user_id)
                            ON DELETE SET NULL
                            ON UPDATE CASCADE
                    )
                ");

                DB::statement("
                    INSERT INTO support_tickets_new (
                        ticket_id,
                        ticket_number,
                        user_id,
                        issue_type,
                        subject,
                        issue_details,
                        preferred_contact,
                        ticket_status,
                        priority,
                        assigned_to,
                        client_event_id,
                        created_at,
                        updated_at,
                        resolved_at
                    )
                    SELECT
                        ticket_id,
                        'AT-' || substr(COALESCE(created_at, datetime('now')), 1, 4) || '-' || printf('%06d', ticket_id),
                        user_id,
                        issue_type,
                        CASE
                            WHEN length(trim(issue_details)) > 60 THEN substr(trim(issue_details), 1, 60)
                            ELSE trim(issue_details)
                        END,
                        issue_details,
                        'email',
                        ticket_status,
                        'normal',
                        NULL,
                        client_event_id,
                        created_at,
                        updated_at,
                        CASE WHEN ticket_status = 'resolved' THEN updated_at ELSE NULL END
                    FROM support_tickets
                ");

                DB::statement('DROP TABLE support_tickets');
                DB::statement('ALTER TABLE support_tickets_new RENAME TO support_tickets');

                DB::statement('CREATE UNIQUE INDEX support_tickets_ticket_number_unique ON support_tickets(ticket_number)');
                DB::statement('CREATE UNIQUE INDEX support_tickets_client_event_id_unique ON support_tickets(client_event_id)');
                DB::statement('CREATE INDEX idx_support_tickets_user_created ON support_tickets(user_id, created_at)');
                DB::statement('CREATE INDEX idx_support_tickets_status_created ON support_tickets(ticket_status, created_at)');
                DB::statement('CREATE INDEX idx_support_tickets_assigned_status ON support_tickets(assigned_to, ticket_status)');
            });
        } finally {
            DB::statement('PRAGMA foreign_keys = ON');
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('support_attachments');
        Schema::dropIfExists('support_replies');
    }
};
