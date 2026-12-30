<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreAgriculturalRuleRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'rule_name' => ['required', 'string', 'max:150'],
            'rule_code' => ['nullable', 'string', 'max:80', Rule::unique('agricultural_rules', 'rule_code')],
            'metric_type' => ['required', 'string', Rule::in(['temperature', 'air_humidity', 'soil_humidity', 'soil_moisture_depletion_percent'])],
            'min_threshold' => ['required', 'numeric'],
            'max_threshold' => ['required', 'numeric', 'gte:min_threshold'],
            'unit' => ['nullable', 'string', 'max:32'],
            'severity' => ['sometimes', 'string', Rule::in(['info', 'normal', 'warning', 'critical'])],
            'condition_type' => ['sometimes', 'string', Rule::in(['outside_range', 'below_min', 'above_max', 'within_range', 'single_threshold', 'range'])],
            'operator' => ['nullable', 'string', Rule::in(['<', '<=', '>', '>=', '=', 'between', 'outside_range'])],
            'crop_type' => ['nullable', 'string', 'max:120'],
            'region_scope' => ['nullable', 'string', 'max:500'],
            'growth_stage' => ['nullable', 'string', 'max:120'],
            'validation_status' => ['sometimes', 'string', Rule::in(['needs_review', 'needs_local_validation', 'not_implementable_with_current_sensors', 'approved', 'rejected'])],
            'evidence_level' => ['nullable', 'string', 'max:80'],
            'metric_definition' => ['nullable', 'string', 'max:1000'],
            'source_code' => ['nullable', 'string', 'max:80'],
            'source_title' => ['nullable', 'string', 'max:300'],
            'source_authors' => ['nullable', 'string', 'max:300'],
            'source_year' => ['nullable', 'integer', 'between:1900,2100'],
            'source_url' => ['nullable', 'url', 'max:500'],
            'source_page' => ['nullable', 'string', 'max:120'],
            'applicability_notes' => ['nullable', 'string', 'max:1500'],
            'aggregation_method' => ['sometimes', 'string', Rule::in(['instant', 'daily_mean', 'rolling_mean', 'latest_valid'])],
            'aggregation_window_minutes' => ['nullable', 'integer', 'min:1'],
            'min_sample_count' => ['nullable', 'integer', 'min:1'],
            'requires_soil_profile' => ['sometimes', 'boolean'],
            'requires_validated_calibration' => ['sometimes', 'boolean'],
            'priority' => ['sometimes', 'integer', 'min:1'],
            'recommendation_type' => ['sometimes', 'string', 'max:48'],
            'is_active' => ['sometimes', 'boolean'],
            'recommendation_template_ar' => ['nullable', 'string', 'max:1000'],
        ];
    }
}
