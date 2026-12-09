<?php

namespace App\Http\Requests\Farm;

use Illuminate\Foundation\Http\FormRequest;

class UpdateFarmRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FarmPolicy in controller
    }

    public function rules(): array
    {
        return [
            'farm_name' => ['sometimes', 'string', 'max:150'],
            'governorate' => ['sometimes', 'string', 'max:100'],
            'district' => ['sometimes', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'crop_type' => ['nullable', 'string', 'max:100'],
        ];
    }
}
