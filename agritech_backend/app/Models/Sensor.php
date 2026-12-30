<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Support\Carbon;

class Sensor extends Model
{
    use HasFactory;

    public const CONNECTED_WINDOW_MINUTES = 30;

    protected $table = 'sensors';

    protected $primaryKey = 'sensor_id';

    protected $fillable = [
        'field_id',
        'device_id',
        'serial_number',
        'sensor_type',
        'description',
        'unit_of_measure',
        'status',
        'connection_state',
        'last_seen_at',
        'installation_date',
    ];

    protected $appends = [
        'effective_connection_state',
    ];

    protected function casts(): array
    {
        return [
            'field_id' => 'integer',
            'device_id' => 'integer',
            'installation_date' => 'date',
            'last_seen_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function getEffectiveConnectionStateAttribute(): string
    {
        if ($this->last_seen_at === null) {
            return 'not_connected';
        }

        if ($this->status !== 'active') {
            return 'disconnected';
        }

        return $this->last_seen_at->greaterThanOrEqualTo(
            Carbon::now()->subMinutes(self::CONNECTED_WINDOW_MINUTES)
        )
            ? 'connected'
            : 'disconnected';
    }

    public function field(): BelongsTo
    {
        return $this->belongsTo(Field::class, 'field_id', 'field_id');
    }

    public function device(): BelongsTo
    {
        return $this->belongsTo(Esp32Device::class, 'device_id', 'device_id');
    }

    public function readings(): HasMany
    {
        return $this->hasMany(SensorReading::class, 'sensor_id', 'sensor_id');
    }

    public function latestReading(): HasOne
    {
        return $this->hasOne(SensorReading::class, 'sensor_id', 'sensor_id')
            ->latestOfMany('reading_id');
    }

    public function calibrations(): HasMany
    {
        return $this->hasMany(SoilSensorCalibration::class, 'sensor_id', 'sensor_id');
    }
}
