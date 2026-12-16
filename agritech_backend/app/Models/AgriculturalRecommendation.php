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
        'recommendation_text',
        'recommended_at',
    ];

    protected $appends = [
        'recommendation_text_ar',
        'recommendation_text_en',
    ];

    protected function casts(): array
    {
        return [
            'recommended_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function getRecommendationTextArAttribute(): string
    {
        $ruleName = $this->rule?->rule_name;
        $metric = $this->rule?->metric_type;
        if ($ruleName && $metric) {
            $metricAr = match ($metric) {
                'temperature' => 'درجة الحرارة',
                'air_humidity' => 'رطوبة الهواء',
                'soil_humidity' => 'رطوبة التربة المعايرة',
                default => $metric,
            };

            return "تم تفعيل القاعدة الزراعية «{$ruleName}» بناءً على قياس {$metricAr}. يُرجى فحص الحقل واتخاذ الإجراء اليدوي المناسب.";
        }

        return (string) $this->recommendation_text;
    }

    public function getRecommendationTextEnAttribute(): string
    {
        return (string) $this->recommendation_text;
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
