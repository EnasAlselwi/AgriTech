<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Buyer extends Model
{
    use HasFactory;

    protected $table = 'buyers';

    protected $primaryKey = 'buyer_id';

    protected $fillable = [
        'user_id',
        'buyer_name',
        'profile_status',
    ];

    protected function casts(): array
    {
        return [
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id', 'user_id');
    }

    public function cart(): HasOne
    {
        return $this->hasOne(Cart::class, 'buyer_id', 'buyer_id');
    }

    public function reservationOrders(): HasMany
    {
        return $this->hasMany(ReservationOrder::class, 'buyer_id', 'buyer_id');
    }

    public function productReviews(): HasMany
    {
        return $this->hasMany(ProductReview::class, 'buyer_id', 'buyer_id');
    }
}
