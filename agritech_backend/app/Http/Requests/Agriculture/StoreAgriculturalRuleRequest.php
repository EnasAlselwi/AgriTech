<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;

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
            'metric_type' => ['required', 'string', 'max:80', 'not_in:soil_moisture_raw_adc'],
            'min_threshold' => ['required', 'numeric'],
            'max_threshold' => ['required', 'numeric', 'gte:min_threshold'],
        ];
    }

    public function messages(): array
    {
        return [
            'metric_type.not_in' => 'Uncalibrated YL-69 raw ADC values (soil_moisture_raw_adc) cannot be used to trigger automatic irrigation recommendations.',
        ];
    }
}
