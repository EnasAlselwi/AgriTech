<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DeviceKey extends Model
{
    use HasFactory;

    protected $table = 'device_keys';

    protected $primaryKey = 'key_id';

    protected $fillable = [
        'device_id',
        'key_hash',
        'issued_at',
        'expires_at',
        'revoked',
        'revoke_others_on_first_use',
        'revoked_at',
        'last_used_at',
    ];

    protected $hidden = [
        'key_hash',
    ];

    protected function casts(): array
    {
        return [
            'revoked' => 'boolean',
            'revoke_others_on_first_use' => 'boolean',
            'issued_at' => 'datetime',
            'expires_at' => 'datetime',
            'revoked_at' => 'datetime',
            'last_used_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function device(): BelongsTo
    {
        return $this->belongsTo(Esp32Device::class, 'device_id', 'device_id');
    }
}
