<?php

namespace App\Http\Requests\Farm;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateFieldRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FieldPolicy in controller
    }

    public function rules(): array
    {
        $field = $this->route('field');

        return [
            'field_name' => [
                'sometimes',
                'string',
                'max:150',
                Rule::unique('fields', 'field_name')
                    ->where('farm_id', $field?->farm_id)
                    ->ignore($field?->field_id, 'field_id'),
            ],
            'area_value' => ['nullable', 'required_with:area_unit', 'numeric', 'gt:0'],
            'area_unit' => ['nullable', 'required_with:area_value', 'string', Rule::in(['m2', 'hectare', 'acre'])],
            'crop_type' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string'],
        ];
    }
}
