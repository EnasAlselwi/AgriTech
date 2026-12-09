<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CreateReservationOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isBuyer() === true;
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('phone')) {
            $raw = $this->input('phone');
            if (is_string($raw)) {
                $normalized = preg_replace('/[\s\-]+/', '', trim($raw));
                $this->merge([
                    'phone' => ($normalized === '' || $normalized === null) ? null : $normalized,
                ]);
            }
        }
    }

    public function rules(): array
    {
        $user = $this->user();
        $hasSavedPhone = $user !== null && is_string($user->phone) && trim($user->phone) !== '';

        $phoneRules = [
            $hasSavedPhone ? 'sometimes' : 'required',
            $hasSavedPhone ? 'nullable' : 'filled',
            'string',
            'min:7',
            'max:30',
            'regex:/^\+?[0-9]{7,20}$/',
            Rule::unique('users', 'phone')->ignore($user?->user_id, 'user_id'),
        ];

        return [
            'reservation_expires_at' => ['required', 'date', 'after:now'],
            'description' => ['nullable', 'string', 'max:500'],
            'phone' => $phoneRules,
        ];
    }

    public function messages(): array
    {
        return [
            'phone.required' => 'A valid phone number is required to complete your reservation order.',
            'phone.regex' => 'The phone number format is invalid. Use 7 to 20 digits with an optional leading +.',
            'phone.unique' => 'This phone number is already associated with another account.',
        ];
    }
}
