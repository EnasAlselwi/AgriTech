<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isFarmer() === true;
    }

    public function rules(): array
    {
        return [
            'farm_id' => ['required', 'integer', 'exists:farms,farm_id'],
            'product_name' => ['required', 'string', 'max:150'],
            'description' => ['nullable', 'string'],
            'price' => ['required', 'integer', 'min:0'],
            'currency' => ['required', 'string', Rule::in(['USD', 'YER'])],
            'available_quantity' => ['required', 'integer', 'min:0'],
            'unit_of_measure' => ['required', 'string', Rule::in(['kg', 'g', 'liter', 'box', 'unit'])],
            'processing_method' => ['nullable', 'string', 'max:100'],
            'agricultural_region' => ['nullable', 'string', 'max:150'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }
}
