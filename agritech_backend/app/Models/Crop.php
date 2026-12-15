<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Crop extends Model
{
    protected $table = 'crops';

    protected $primaryKey = 'crop_id';

    protected $fillable = [
        'category_id',
        'code',
        'name_ar',
        'name_en',
        'is_active',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'category_id' => 'integer',
            'is_active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(CropCategory::class, 'category_id', 'category_id');
    }

    public function varieties(): HasMany
    {
        return $this->hasMany(CropVariety::class, 'crop_id', 'crop_id')
            ->orderBy('sort_order')
            ->orderBy('variety_id');
    }

    public function activeVarieties(): HasMany
    {
        return $this->varieties()->where('is_active', true);
    }

    public function fields(): HasMany
    {
        return $this->hasMany(Field::class, 'crop_id', 'crop_id');
    }
}
