<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

class Esp32Device extends Model
{
    use HasFactory;

    public const CONNECTED_WINDOW_MINUTES = 30;

    protected $table = 'esp32_devices';

    protected $primaryKey = 'device_id';

    protected $fillable = [
        'farmer_id',
        'device_code',
        'device_name',
        'status',
        'connection_state',
        'last_seen_at',
        'firmware_version',
    ];

    protected $appends = [
        'effective_connection_state',
    ];

    protected function casts(): array
    {
        return [
            'farmer_id' => 'integer',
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

    public function farmer(): BelongsTo
    {
        return $this->belongsTo(Farmer::class, 'farmer_id', 'farmer_id');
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
