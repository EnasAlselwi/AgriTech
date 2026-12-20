<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Farmer extends Model
{
    use HasFactory;

    protected $table = 'farmers';

    protected $primaryKey = 'farmer_id';

    protected $fillable = [
        'user_id',
        'full_name',
        'governorate',
        'district',
        'avatar_url',
    ];

    protected function casts(): array
    {
        return [
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id', 'user_id');
    }

    public function farms(): HasMany
    {
        return $this->hasMany(Farm::class, 'farmer_id', 'farmer_id');
    }
}
