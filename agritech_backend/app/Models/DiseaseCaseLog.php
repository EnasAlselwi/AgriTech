<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DiseaseCaseLog extends Model
{
    use HasFactory;

    protected $table = 'disease_case_logs';

    protected $primaryKey = 'case_id';

    protected $fillable = [
        'farm_id',
        'disease_id',
        'detected_at',
        'confidence_score',
        'gatekeeper_score',
        'image_url',
        'client_event_id',
        'predicted_label',
        'model_version',
        'probabilities_json',
        'verification_status',
        'verified_by',
        'verified_at',
        'verification_note',
    ];

    protected function casts(): array
    {
        return [
            'confidence_score' => 'float',
            'gatekeeper_score' => 'float',
            'probabilities_json' => 'array',
            'detected_at' => 'datetime',
            'verified_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function farm(): BelongsTo
    {
        return $this->belongsTo(Farm::class, 'farm_id', 'farm_id');
    }

    public function disease(): BelongsTo
    {
        return $this->belongsTo(Disease::class, 'disease_id', 'disease_id');
    }
}
