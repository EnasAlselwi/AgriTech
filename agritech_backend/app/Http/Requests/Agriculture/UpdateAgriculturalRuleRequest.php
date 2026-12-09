<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;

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
            'metric_type' => ['sometimes', 'string', 'max:80'],
            'min_threshold' => ['sometimes', 'numeric'],
            'max_threshold' => ['sometimes', 'numeric', 'gte:min_threshold'],
        ];
    }
}
