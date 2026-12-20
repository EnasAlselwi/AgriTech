<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Farm extends Model
{
    use HasFactory;

    protected $table = 'farms';

    protected $primaryKey = 'farm_id';

    protected $fillable = [
        'farmer_id',
        'farm_name',
        'governorate',
        'governorate_id',
        'district',
        'district_id',
        'address',
        'image_url',
        'client_event_id',
    ];

    protected function casts(): array
    {
        return [
            'governorate_id' => 'integer',
            'district_id' => 'integer',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function farmer(): BelongsTo
    {
        return $this->belongsTo(Farmer::class, 'farmer_id', 'farmer_id');
    }

    public function governorateRef(): BelongsTo
    {
        return $this->belongsTo(Governorate::class, 'governorate_id', 'governorate_id');
    }

    public function districtRef(): BelongsTo
    {
        return $this->belongsTo(District::class, 'district_id', 'district_id');
    }

    public function fields(): HasMany
    {
        return $this->hasMany(Field::class, 'farm_id', 'farm_id');
    }

    public function diseaseCaseLogs(): HasMany
    {
        return $this->hasMany(DiseaseCaseLog::class, 'farm_id', 'farm_id');
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class, 'farm_id', 'farm_id');
    }
}
