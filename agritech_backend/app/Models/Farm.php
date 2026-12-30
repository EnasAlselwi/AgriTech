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
        'district',
        'address',
        'image_url',
        'client_event_id',
    ];

    protected function casts(): array
    {
        return [
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function farmer(): BelongsTo
    {
        return $this->belongsTo(Farmer::class, 'farmer_id', 'farmer_id');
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

    public function soilProfiles(): HasMany
    {
        return $this->hasMany(FarmSoilProfile::class, 'farm_id', 'farm_id');
    }
}
