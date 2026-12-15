<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Governorate extends Model
{
    protected $table = 'governorates';

    protected $primaryKey = 'governorate_id';

    public const TYPE_GOVERNORATE = 'governorate';

    public const TYPE_CAPITAL_MUNICIPALITY = 'capital_municipality';

    protected $fillable = [
        'code',
        'admin_type',
        'iso_code',
        'pcode',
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

    public function districts(): HasMany
    {
        return $this->hasMany(District::class, 'governorate_id', 'governorate_id')
            ->orderBy('sort_order')
            ->orderBy('district_id');
    }

    public function activeDistricts(): HasMany
    {
        return $this->districts()->where('is_active', true);
    }

    public function farms(): HasMany
    {
        return $this->hasMany(Farm::class, 'governorate_id', 'governorate_id');
    }
}
