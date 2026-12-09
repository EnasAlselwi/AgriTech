<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;

class GoogleAuthRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'id_token' => ['required', 'string', 'min:20', 'max:4096'],
        ];
    }

    public function messages(): array
    {
        return [
            'id_token.required' => 'A valid Firebase ID token is required for Google authentication.',
            'id_token.string' => 'The Firebase ID token must be a string.',
        ];
    }
}
