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
            'metric_type' => ['required', 'string', 'max:80'],
            'min_threshold' => ['required', 'numeric'],
            'max_threshold' => ['required', 'numeric', 'gte:min_threshold'],
        ];
    }
}
