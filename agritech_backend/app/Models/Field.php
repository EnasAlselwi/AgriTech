<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Field extends Model
{
    use HasFactory;

    protected $table = 'fields';

    protected $primaryKey = 'field_id';

    protected $fillable = [
        'farm_id',
        'field_name',
        'area_value',
        'area_unit',
        'crop_type',
        'crop_id',
        'variety_id',
        'notes',
        'client_event_id',
    ];

    protected function casts(): array
    {
        return [
            'area_value' => 'float',
            'crop_id' => 'integer',
            'variety_id' => 'integer',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function farm(): BelongsTo
    {
        return $this->belongsTo(Farm::class, 'farm_id', 'farm_id');
    }

    public function crop(): BelongsTo
    {
        return $this->belongsTo(Crop::class, 'crop_id', 'crop_id');
    }

    public function variety(): BelongsTo
    {
        return $this->belongsTo(CropVariety::class, 'variety_id', 'variety_id');
    }

    public function sensors(): HasMany
    {
        return $this->hasMany(Sensor::class, 'field_id', 'field_id');
    }
}
