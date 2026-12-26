<?php

namespace App\Http\Requests\Farm;

use Illuminate\Foundation\Http\FormRequest;

class StoreFarmRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isFarmer() === true;
    }

    public function rules(): array
    {
        return [
            'farm_name' => ['required', 'string', 'max:150'],
            'governorate' => ['required', 'string', 'max:100'],
            'district' => ['required', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'image' => ['nullable', 'file', 'image', 'mimes:jpeg,png,jpg,webp', 'max:5120'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }
}
