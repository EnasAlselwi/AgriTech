<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;

class StoreProductImageRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by ProductPolicy in controller
    }

    public function rules(): array
    {
        return [
            'image_url' => ['required', 'string', 'max:500'],
            'is_primary' => ['sometimes', 'boolean'],
        ];
    }
}
