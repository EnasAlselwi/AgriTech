<?php

namespace App\Http\Requests\Auth;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $updates = [];

        if ($this->has('email') && is_string($this->input('email'))) {
            $updates['email'] = strtolower(trim($this->input('email')));
        }

        if ($this->has('username') && is_string($this->input('username'))) {
            $updates['username'] = trim($this->input('username'));
        }

        if ($this->has('phone')) {
            $phone = is_string($this->input('phone')) ? trim($this->input('phone')) : null;
            $updates['phone'] = ($phone === '' || $phone === null) ? null : $phone;
        }

        $isMobile = $this->isMobileClient();
        if (! $this->has('role') || $this->input('role') === null || $this->input('role') === '') {
            $updates['role'] = $isMobile ? 'farmer' : 'buyer';
        } elseif (is_string($this->input('role'))) {
            $updates['role'] = strtolower(trim($this->input('role')));
        }

        if ($updates !== []) {
            $this->merge($updates);
        }
    }

    public function isMobileClient(): bool
    {
        $platform = strtolower(trim((string) ($this->header('X-Client-Platform') ?: $this->input('client_platform', ''))));

        return $platform === 'mobile';
    }

    public function rules(): array
    {
        $allowedRoles = $this->isMobileClient() ? ['farmer'] : ['farmer', 'buyer'];

        return [
            'username' => ['required', 'string', 'max:60', 'unique:users,username'],
            'first_name' => ['required', 'string', 'max:80'],
            'last_name' => ['required', 'string', 'max:80'],
            'email' => ['required', 'email', 'max:150', 'unique:users,email'],
            'password' => ['required', 'string', 'min:8'],
            'phone' => ['nullable', 'string', 'min:7', 'max:30', 'unique:users,phone'],
            'role' => ['required', 'string', Rule::in($allowedRoles)],
        ];
    }

    public function messages(): array
    {
        return [
            'email.unique' => 'An account with this email address already exists.',
            'phone.unique' => 'This phone number is already associated with another account.',
            'role.in' => $this->isMobileClient()
                ? 'Mobile app registration is exclusively for farmers. Buyer accounts must register on the web marketplace.'
                : 'Public registration only supports buyer or farmer roles.',
        ];
    }
}
