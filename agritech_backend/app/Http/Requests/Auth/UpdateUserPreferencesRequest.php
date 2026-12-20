<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateUserPreferencesRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function rules(): array
    {
        return [
            'preferred_language' => ['sometimes', 'string', Rule::in(['ar', 'en'])],
            'notifications_enabled' => ['sometimes', 'boolean'],
        ];
    }
}
