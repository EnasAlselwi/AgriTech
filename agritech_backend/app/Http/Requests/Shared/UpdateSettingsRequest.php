<?php

namespace App\Http\Requests\Shared;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateSettingsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'settings' => ['required', 'array', 'min:1'],
            'settings.*.setting_key' => ['required', 'string', 'max:120'],
            'settings.*.setting_value' => ['nullable', 'string'],
            'settings.*.value_type' => ['sometimes', 'string', Rule::in(['string', 'number', 'boolean', 'json'])],
            'settings.*.description' => ['nullable', 'string', 'max:500'],
            'settings.*.is_public' => ['sometimes', 'boolean'],
        ];
    }
}
