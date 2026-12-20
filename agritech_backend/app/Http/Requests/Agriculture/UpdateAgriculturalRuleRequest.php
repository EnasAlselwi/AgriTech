<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateAgriculturalRuleRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'rule_name' => ['sometimes', 'string', 'max:150'],
            'metric_type' => ['sometimes', 'string', Rule::in(['temperature', 'air_humidity', 'soil_humidity'])],
            'min_threshold' => ['sometimes', 'numeric'],
            'max_threshold' => ['sometimes', 'numeric', 'gte:min_threshold'],
            'condition_type' => ['sometimes', 'string', Rule::in(['outside_range', 'below_min', 'above_max', 'within_range'])],
            'is_active' => ['sometimes', 'boolean'],
            'recommendation_template_ar' => ['nullable', 'string', 'max:1000'],
        ];
    }
}
