<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class AgriculturalReference extends Model
{
    use HasFactory;

    protected $table = 'agricultural_references';

    protected $primaryKey = 'reference_id';

    protected $fillable = [
        'title',
        'publisher',
        'source_url',
        'publication_year',
        'reference_type',
        'notes',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'publication_year' => 'integer',
            'is_active' => 'boolean',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function diseases(): HasMany
    {
        return $this->hasMany(Disease::class, 'reference_id', 'reference_id');
    }

    public function treatments(): HasMany
    {
        return $this->hasMany(Treatment::class, 'reference_id', 'reference_id');
    }
}
