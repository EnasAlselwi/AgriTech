<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Notification extends Model
{
    use HasFactory;

    protected $table = 'notifications';

    protected $primaryKey = 'notification_id';

    protected $fillable = [
        'user_id',
        'reservation_order_id',
        'title',
        'message',
        'notification_type',
        'read_status',
        'notification_timestamp',
        'reference_id',
    ];

    protected function casts(): array
    {
        return [
            'notification_timestamp' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id', 'user_id');
    }

    public function reservationOrder(): BelongsTo
    {
        return $this->belongsTo(ReservationOrder::class, 'reservation_order_id', 'reservation_order_id');
    }
}
