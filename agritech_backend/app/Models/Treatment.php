<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Treatment extends Model
{
    use HasFactory;

    protected $table = 'treatments';

    protected $primaryKey = 'treatment_id';

    protected $fillable = [
        'treatment_name',
        'treatment_type',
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

    public function diseases(): BelongsToMany
    {
        return $this->belongsToMany(
            Disease::class,
            'disease_treatments',
            'treatment_id',
            'disease_id',
            'treatment_id',
            'disease_id',
        )->withPivot('created_at');
    }
}
