<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SoilSensorCalibrationPoint extends Model
{
    public $timestamps = false;

    protected $table = 'soil_sensor_calibration_points';

    protected $primaryKey = 'calibration_point_id';

    protected $fillable = [
        'calibration_id',
        'point_order',
        'raw_adc',
        'reference_vwc_fraction',
        'replicate_count',
        'reference_method',
        'measured_at',
        'notes',
    ];

    protected function casts(): array
    {
        return [
            'calibration_id' => 'integer',
            'point_order' => 'integer',
            'raw_adc' => 'integer',
            'reference_vwc_fraction' => 'float',
            'replicate_count' => 'integer',
        ];
    }

    public function calibration(): BelongsTo
    {
        return $this->belongsTo(SoilSensorCalibration::class, 'calibration_id', 'calibration_id');
    }
}
