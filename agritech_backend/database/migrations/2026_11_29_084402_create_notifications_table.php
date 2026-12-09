<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        DB::statement("
            CREATE TABLE notifications (
                notification_id INTEGER PRIMARY KEY AUTOINCREMENT,

                user_id INTEGER NOT NULL,

                reservation_order_id INTEGER,

                title TEXT NOT NULL,

                message TEXT NOT NULL,

                notification_type TEXT NOT NULL
                    CHECK (
                        notification_type IN (
                            'sensor_alert',
                            'disease_alert',
                            'system',
                            'reservation_order',
                            'inquiry'
                        )
                    ),

                read_status TEXT NOT NULL DEFAULT 'unread'
                    CHECK (
                        read_status IN ('read', 'unread')
                    ),

                notification_timestamp TEXT NOT NULL
                    DEFAULT (datetime('now')),

                reference_id INTEGER,

                created_at TEXT NOT NULL DEFAULT (datetime('now')),
                updated_at TEXT NOT NULL DEFAULT (datetime('now')),

                FOREIGN KEY (user_id)
                    REFERENCES users(user_id)
                    ON DELETE RESTRICT
                    ON UPDATE CASCADE,

                FOREIGN KEY (reservation_order_id)
                    REFERENCES reservation_orders(reservation_order_id)
                    ON DELETE SET NULL
                    ON UPDATE CASCADE
            )
        ");

        DB::statement("
            CREATE INDEX idx_notifications_user_read_ts
            ON notifications(user_id, read_status, notification_timestamp)
        ");

        DB::statement("
            CREATE INDEX idx_notifications_order_id
            ON notifications(reservation_order_id)
        ");
    }

    public function down(): void
    {
        Schema::dropIfExists('notifications');
    }
};
