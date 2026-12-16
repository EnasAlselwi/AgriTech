<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CropCategory extends Model
{
    protected $table = 'crop_categories';

    protected $primaryKey = 'category_id';

    protected $fillable = [
        'code',
        'name_ar',
        'name_en',
        'is_active',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function crops(): HasMany
    {
        return $this->hasMany(Crop::class, 'category_id', 'category_id')
            ->orderBy('sort_order')
            ->orderBy('crop_id');
    }

    public function activeCrops(): HasMany
    {
        return $this->crops()->where('is_active', true);
    }
}
