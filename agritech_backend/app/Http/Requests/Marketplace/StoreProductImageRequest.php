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
            'image' => ['required_without:image_url', 'nullable', 'image', 'mimes:jpeg,jpg,png,webp', 'max:5120'],
            // تقييد الرابط البديل ليقبل بروتوكول http/https أو مسار التخزين المحلي فقط
            'image_url' => ['required_without:image', 'nullable', 'string', 'max:500', 'regex:/^(https?:\/\/|\/storage\/)/i'],
            'is_primary' => ['sometimes', 'boolean'],
        ];
    }
}
