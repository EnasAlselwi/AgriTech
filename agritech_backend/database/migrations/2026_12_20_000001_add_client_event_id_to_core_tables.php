<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Add nullable unique `client_event_id` to core offline-created resources
     * to support idempotent retry handling without modifying existing rows.
     */
    private array $tables = [
        'farms',
        'fields',
        'products',
        'support_tickets',
    ];

    public function up(): void
    {
        foreach ($this->tables as $tableName) {
            if (! Schema::hasColumn($tableName, 'client_event_id')) {
                Schema::table($tableName, function (Blueprint $table): void {
                    $table->string('client_event_id', 100)->nullable()->unique();
                });
            }
        }
    }

    public function down(): void
    {
        foreach ($this->tables as $tableName) {
            if (Schema::hasColumn($tableName, 'client_event_id')) {
                Schema::table($tableName, function (Blueprint $table) use ($tableName): void {
                    $table->dropUnique("{$tableName}_client_event_id_unique");
                    $table->dropColumn('client_event_id');
                });
            }
        }
    }
};
