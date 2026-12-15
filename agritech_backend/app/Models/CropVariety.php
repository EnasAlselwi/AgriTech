<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CropVariety extends Model
{
    protected $table = 'crop_varieties';

    protected $primaryKey = 'variety_id';

    protected $fillable = [
        'crop_id',
        'code',
        'name_ar',
        'name_en',
        'is_active',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'crop_id' => 'integer',
            'is_active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function crop(): BelongsTo
    {
        return $this->belongsTo(Crop::class, 'crop_id', 'crop_id');
    }

    public function fields(): HasMany
    {
        return $this->hasMany(Field::class, 'variety_id', 'variety_id');
    }
}
