<?php

namespace App\Http\Requests\Farm;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreFieldRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FarmPolicy on parent farm
    }

    public function rules(): array
    {
        $farmId = $this->route('farm')?->farm_id;

        return [
            'field_name' => [
                'required',
                'string',
                'max:150',
                Rule::unique('fields', 'field_name')->where('farm_id', $farmId),
            ],
            'area_value' => ['nullable', 'required_with:area_unit', 'numeric', 'gt:0'],
            'area_unit' => ['nullable', 'required_with:area_value', 'string', Rule::in(['m2', 'hectare', 'acre'])],
            'crop_type' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string'],
        ];
    }
}
