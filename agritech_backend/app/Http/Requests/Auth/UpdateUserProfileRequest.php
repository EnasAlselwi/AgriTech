<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateUserProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('phone')) {
            $phone = is_string($this->input('phone')) ? trim($this->input('phone')) : null;
            $this->merge([
                'phone' => ($phone === '' || $phone === null) ? null : $phone,
            ]);
        }
    }

    public function rules(): array
    {
        $userId = $this->user()?->user_id;

        return [
            'username' => ['sometimes', 'string', 'max:60', Rule::unique('users', 'username')->ignore($userId, 'user_id')],
            'first_name' => ['sometimes', 'string', 'max:80'],
            'last_name' => ['sometimes', 'string', 'max:80'],
            'phone' => ['sometimes', 'nullable', 'string', 'min:7', 'max:30', Rule::unique('users', 'phone')->ignore($userId, 'user_id')],
            'preferred_language' => ['sometimes', 'string', Rule::in(['ar', 'en'])],
            'notifications_enabled' => ['sometimes', 'boolean'],
            'avatar' => ['sometimes', 'file', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
        ];
    }
}
