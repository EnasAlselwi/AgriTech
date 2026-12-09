<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Sensor extends Model
{
    use HasFactory;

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
        'installation_date',
    ];

    protected function casts(): array
    {
        return [
            'installation_date' => 'date',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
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
}
