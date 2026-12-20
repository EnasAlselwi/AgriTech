<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Product extends Model
{
    use HasFactory;

    public const QUANTITY_SCALE = 1000;

    public const MONEY_SCALE = 100;

    public const SUBSTANTIVE_FIELDS = [
        'product_name',
        'description',
        'price',
        'currency',
        'unit_of_measure',
        'processing_method',
        'agricultural_region',
    ];

    protected $table = 'products';

    protected $primaryKey = 'product_id';

    // استبعاد الحقول الإدارية الحساسة (publication_status, moderated_by, moderated_at) من التعديل الجماعي
    protected $fillable = [
        'farm_id',
        'product_name',
        'description',
        'price',
        'currency',
        'available_quantity',
        'unit_of_measure',
        'published_at',
        'moderation_note',
        'processing_method',
        'agricultural_region',
        'client_event_id',
    ];

    protected function casts(): array
    {
        return [
            'price' => 'integer',
            'available_quantity' => 'integer',
            'published_at' => 'datetime',
            'moderated_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::creating(function (Product $product): void {
            if (! $product->publication_status) {
                $product->publication_status = 'pending';
            }

            if ($product->publication_status !== 'approved') {
                $product->published_at = null;
            }
        });

        static::updating(function (Product $product): void {
            $wasApproved = $product->getOriginal('publication_status') === 'approved';
            $isModerationChange = $product->isDirty('publication_status');

            if ($wasApproved && ! $isModerationChange && $product->isDirty(self::SUBSTANTIVE_FIELDS)) {
                $product->publication_status = 'pending';
                $product->published_at = null;
            }
        });
    }

    public function scopeApproved(Builder $query): Builder
    {
        return $query->where('publication_status', 'approved');
    }

    public function farm(): BelongsTo
    {
        return $this->belongsTo(Farm::class, 'farm_id', 'farm_id');
    }

    public function moderator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'moderated_by', 'user_id');
    }

    public function images(): HasMany
    {
        return $this->hasMany(ProductImage::class, 'product_id', 'product_id');
    }

    public function primaryImage(): HasOne
    {
        return $this->hasOne(ProductImage::class, 'product_id', 'product_id')
            ->where('is_primary', 1);
    }

    public function cartItems(): HasMany
    {
        return $this->hasMany(CartItem::class, 'product_id', 'product_id');
    }

    public function orderDetails(): HasMany
    {
        return $this->hasMany(OrderDetail::class, 'product_id', 'product_id');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(ProductReview::class, 'product_id', 'product_id');
    }
}
