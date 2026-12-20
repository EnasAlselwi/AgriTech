<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class SensorReading extends Model
{
    use HasFactory;

    protected $table = 'sensor_readings';

    protected $primaryKey = 'reading_id';

    protected $fillable = [
        'sensor_id',
        'temperature',
        'air_humidity',
        'soil_humidity',
        'soil_moisture_raw_adc',
        'reading_timestamp',
        'sync_status',
        'client_event_id',
    ];

    protected function casts(): array
    {
        return [
            'temperature' => 'float',
            'air_humidity' => 'float',
            'soil_humidity' => 'float',
            'soil_moisture_raw_adc' => 'integer',
            'reading_timestamp' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function sensor(): BelongsTo
    {
        return $this->belongsTo(Sensor::class, 'sensor_id', 'sensor_id');
    }

    public function recommendations(): HasMany
    {
        return $this->hasMany(AgriculturalRecommendation::class, 'reading_id', 'reading_id');
    }
}
