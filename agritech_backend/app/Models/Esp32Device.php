<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Esp32Device extends Model
{
    use HasFactory;

    protected $table = 'esp32_devices';

    protected $primaryKey = 'device_id';

    protected $fillable = [
        'device_code',
        'device_name',
        'status',
    ];

    protected function casts(): array
    {
        return [
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function deviceKeys(): HasMany
    {
        return $this->hasMany(DeviceKey::class, 'device_id', 'device_id');
    }

    public function sensors(): HasMany
    {
        return $this->hasMany(Sensor::class, 'device_id', 'device_id');
    }
}
