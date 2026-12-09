<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by ProductPolicy in controller
    }

    public function rules(): array
    {
        return [
            'product_name' => ['sometimes', 'string', 'max:150'],
            'description' => ['nullable', 'string'],
            'price' => ['sometimes', 'integer', 'min:0'],
            'currency' => ['sometimes', 'string', Rule::in(['USD', 'YER'])],
            'available_quantity' => ['sometimes', 'integer', 'min:0'],
            'unit_of_measure' => ['sometimes', 'string', Rule::in(['kg', 'g', 'liter', 'box', 'unit'])],
            'processing_method' => ['nullable', 'string', 'max:100'],
            'agricultural_region' => ['nullable', 'string', 'max:150'],
        ];
    }
}
