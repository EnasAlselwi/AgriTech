<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderDetail extends Model
{
    use HasFactory;

    protected $table = 'order_details';

    protected $primaryKey = 'order_detail_id';

    protected $fillable = [
        'reservation_order_id',
        'product_id',
        'requested_quantity',
        'unit_price',
        'item_status',
        'description',
    ];

    protected function casts(): array
    {
        return [
            'requested_quantity' => 'integer',
            'unit_price' => 'integer',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function reservationOrder(): BelongsTo
    {
        return $this->belongsTo(ReservationOrder::class, 'reservation_order_id', 'reservation_order_id');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'product_id', 'product_id');
    }
}
