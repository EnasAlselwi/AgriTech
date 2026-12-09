<?php

namespace App\Http\Requests\Auth;

use App\Services\SocialAuthService;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class SocialAuthRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('provider') && is_string($this->input('provider'))) {
            $this->merge([
                'provider' => strtolower(trim($this->input('provider'))),
            ]);
        }
    }

    public function rules(): array
    {
        return [
            'provider' => [
                'required',
                'string',
                Rule::in([
                    SocialAuthService::PROVIDER_GOOGLE,
                    SocialAuthService::PROVIDER_FACEBOOK,
                ]),
            ],
            'id_token' => ['required', 'string', 'min:20', 'max:4096'],
        ];
    }

    public function messages(): array
    {
        return [
            'provider.required' => 'A social authentication provider is required (google or facebook).',
            'provider.in' => 'Unsupported social authentication provider. Only google and facebook are supported.',
            'id_token.required' => 'A valid Firebase ID token is required for social authentication.',
            'id_token.string' => 'The Firebase ID token must be a string.',
        ];
    }
}
