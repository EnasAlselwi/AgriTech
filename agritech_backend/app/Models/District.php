<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class District extends Model
{
    protected $table = 'districts';

    protected $primaryKey = 'district_id';

    protected $fillable = [
        'governorate_id',
        'code',
        'pcode',
        'name_ar',
        'name_en',
        'is_active',
        'is_official',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'governorate_id' => 'integer',
            'is_active' => 'boolean',
            'is_official' => 'boolean',
            'sort_order' => 'integer',
        ];
    }

    public function governorate(): BelongsTo
    {
        return $this->belongsTo(Governorate::class, 'governorate_id', 'governorate_id');
    }

    public function farms(): HasMany
    {
        return $this->hasMany(Farm::class, 'district_id', 'district_id');
    }
}
