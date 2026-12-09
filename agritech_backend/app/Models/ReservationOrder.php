<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ReservationOrder extends Model
{
    use HasFactory;

    protected $table = 'reservation_orders';

    protected $primaryKey = 'reservation_order_id';

    protected $fillable = [
        'buyer_id',
        'currency',
        'total_price',
        'exchange_rate_usd_to_yer',
        'exchange_rate_effective_at',
        'order_date',
        'reservation_expires_at',
        'order_status',
    ];

    protected function casts(): array
    {
        return [
            'total_price' => 'integer',
            'exchange_rate_usd_to_yer' => 'integer',
            'exchange_rate_effective_at' => 'datetime',
            'order_date' => 'datetime',
            'reservation_expires_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function buyer(): BelongsTo
    {
        return $this->belongsTo(Buyer::class, 'buyer_id', 'buyer_id');
    }

    public function details(): HasMany
    {
        return $this->hasMany(OrderDetail::class, 'reservation_order_id', 'reservation_order_id');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(ProductReview::class, 'reservation_order_id', 'reservation_order_id');
    }

    public function notifications(): HasMany
    {
        return $this->hasMany(Notification::class, 'reservation_order_id', 'reservation_order_id');
    }
}
