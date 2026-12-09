<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ProductReview extends Model
{
    use HasFactory;

    protected $table = 'product_reviews';

    protected $primaryKey = 'review_id';

    protected $fillable = [
        'reservation_order_id',
        'product_id',
        'buyer_id',
        'rating_stars',
        'comment',
    ];

    protected function casts(): array
    {
        return [
            'rating_stars' => 'integer',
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

    public function buyer(): BelongsTo
    {
        return $this->belongsTo(Buyer::class, 'buyer_id', 'buyer_id');
    }
}
