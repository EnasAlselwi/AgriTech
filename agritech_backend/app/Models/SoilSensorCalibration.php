<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class SoilSensorCalibration extends Model
{
    protected $table = 'soil_sensor_calibrations';

    protected $primaryKey = 'calibration_id';

    protected $fillable = [
        'sensor_id',
        'soil_profile_id',
        'dry_raw_value',
        'wet_raw_value',
        'calibration_method',
        'calibration_date',
        'is_validated',
        'calibration_status',
        'output_type',
        'equation_method',
        'r_squared',
        'rmse',
        'validated_by',
        'validated_at',
        'sensor_installation_depth_cm',
        'soil_temperature_c',
        'calibration_notes',
        'notes',
    ];

    protected function casts(): array
    {
        return [
            'sensor_id' => 'integer',
            'soil_profile_id' => 'integer',
            'dry_raw_value' => 'integer',
            'wet_raw_value' => 'integer',
            'is_validated' => 'boolean',
            'r_squared' => 'float',
            'rmse' => 'float',
            'sensor_installation_depth_cm' => 'float',
            'soil_temperature_c' => 'float',
            'calibration_date' => 'datetime',
            'validated_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function sensor(): BelongsTo
    {
        return $this->belongsTo(Sensor::class, 'sensor_id', 'sensor_id');
    }

    public function soilProfile(): BelongsTo
    {
        return $this->belongsTo(FarmSoilProfile::class, 'soil_profile_id', 'soil_profile_id');
    }

    public function points(): HasMany
    {
        return $this->hasMany(SoilSensorCalibrationPoint::class, 'calibration_id', 'calibration_id')
            ->orderBy('point_order');
    }
}
