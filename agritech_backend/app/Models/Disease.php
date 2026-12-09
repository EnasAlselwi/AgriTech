<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Disease extends Model
{
    use HasFactory;

    protected $table = 'diseases';

    protected $primaryKey = 'disease_id';

    protected $fillable = [
        'name_ar',
        'name_en',
        'scientific_name',
        'description',
        'reference_id',
    ];

    protected function casts(): array
    {
        return [
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function reference(): BelongsTo
    {
        return $this->belongsTo(AgriculturalReference::class, 'reference_id', 'reference_id');
    }

    public function treatments(): BelongsToMany
    {
        return $this->belongsToMany(
            Treatment::class,
            'disease_treatments',
            'disease_id',
            'treatment_id',
            'disease_id',
            'treatment_id',
        )->withPivot('created_at');
    }

    public function caseLogs(): HasMany
    {
        return $this->hasMany(DiseaseCaseLog::class, 'disease_id', 'disease_id');
    }
}
