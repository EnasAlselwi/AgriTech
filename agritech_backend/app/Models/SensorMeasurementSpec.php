<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SensorMeasurementSpec extends Model
{
    public $timestamps = false;

    protected $table = 'sensor_measurement_specs';

    protected $primaryKey = 'spec_id';

    protected $fillable = [
        'hardware_model',
        'metric_type',
        'minimum_value',
        'maximum_value',
        'unit',
        'typical_accuracy',
        'maximum_accuracy',
        'resolution',
        'minimum_sampling_interval_seconds',
        'source_code',
        'applicability_notes',
    ];

    protected function casts(): array
    {
        return [
            'minimum_value' => 'float',
            'maximum_value' => 'float',
            'minimum_sampling_interval_seconds' => 'float',
        ];
    }

    public function source(): BelongsTo
    {
        return $this->belongsTo(AgriculturalSource::class, 'source_code', 'source_code');
    }
}
