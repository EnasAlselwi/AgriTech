<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * إضافة معرّف منع التكرار `client_event_id` للموارد الأساسية الأربعة
     * لدعم إعادة إرسال العمليات المحفوظة دون اتصال (Offline Sync) بأمان.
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
