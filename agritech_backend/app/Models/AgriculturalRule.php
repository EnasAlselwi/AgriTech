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
        'metric_type',
        'min_threshold',
        'max_threshold',
        'condition_type',
        'is_active',
        'recommendation_template_ar',
    ];

    protected function casts(): array
    {
        return [
            'min_threshold' => 'float',
            'max_threshold' => 'float',
            'is_active' => 'boolean',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function recommendations(): HasMany
    {
        return $this->hasMany(AgriculturalRecommendation::class, 'rule_id', 'rule_id');
    }
}
