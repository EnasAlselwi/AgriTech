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
        'calibration_id',
        'soil_profile_id',
        'soil_moisture_vwc_fraction',
        'soil_moisture_depletion_percent',
        'data_quality_status',
        'data_quality_notes',
        'firmware_version',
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
            'calibration_id' => 'integer',
            'soil_profile_id' => 'integer',
            'soil_moisture_vwc_fraction' => 'float',
            'soil_moisture_depletion_percent' => 'float',
            'reading_timestamp' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function calibration(): BelongsTo
    {
        return $this->belongsTo(SoilSensorCalibration::class, 'calibration_id', 'calibration_id');
    }

    public function soilProfile(): BelongsTo
    {
        return $this->belongsTo(FarmSoilProfile::class, 'soil_profile_id', 'soil_profile_id');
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
