<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class AgriculturalRule extends Model
{
    use HasFactory;

    protected $table = 'agricultural_rules';

    protected $primaryKey = 'rule_id';

    protected $fillable = [
        'rule_name',
        'rule_code',
        'metric_type',
        'min_threshold',
        'max_threshold',
        'unit',
        'severity',
        'condition_type',
        'operator',
        'crop_type',
        'region_scope',
        'growth_stage',
        'validation_status',
        'evidence_level',
        'metric_definition',
        'source_code',
        'source_title',
        'source_authors',
        'source_year',
        'source_url',
        'source_page',
        'applicability_notes',
        'aggregation_method',
        'aggregation_window_minutes',
        'min_sample_count',
        'requires_soil_profile',
        'requires_validated_calibration',
        'priority',
        'recommendation_type',
        'is_active',
        'recommendation_template_ar',
    ];

    protected function casts(): array
    {
        return [
            'min_threshold' => 'float',
            'max_threshold' => 'float',
            'source_year' => 'integer',
            'aggregation_window_minutes' => 'integer',
            'min_sample_count' => 'integer',
            'requires_soil_profile' => 'boolean',
            'requires_validated_calibration' => 'boolean',
            'priority' => 'integer',
            'is_active' => 'boolean',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function source(): \Illuminate\Database\Eloquent\Relations\BelongsTo
    {
        return $this->belongsTo(AgriculturalSource::class, 'source_code', 'source_code');
    }

    public function recommendations(): HasMany
    {
        return $this->hasMany(AgriculturalRecommendation::class, 'rule_id', 'rule_id');
    }
}
