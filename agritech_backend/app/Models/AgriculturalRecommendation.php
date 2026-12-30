<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AgriculturalRecommendation extends Model
{
    use HasFactory;

    protected $table = 'agricultural_recommendations';

    protected $primaryKey = 'recommendation_id';

    protected $fillable = [
        'reading_id',
        'rule_id',
        'diagnosis_text',
        'recommendation_text',
        'evaluation_value',
        'evaluation_unit',
        'evaluation_window_start',
        'evaluation_window_end',
        'context_notes',
        'recommended_at',
        'is_completed',
        'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'evaluation_value' => 'float',
            'recommended_at' => 'datetime',
            'is_completed' => 'boolean',
            'completed_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function reading(): BelongsTo
    {
        return $this->belongsTo(SensorReading::class, 'reading_id', 'reading_id');
    }

    public function rule(): BelongsTo
    {
        return $this->belongsTo(AgriculturalRule::class, 'rule_id', 'rule_id');
    }
}
