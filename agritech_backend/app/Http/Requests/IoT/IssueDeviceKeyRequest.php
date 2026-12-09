<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;

class IssueDeviceKeyRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'expires_at' => ['nullable', 'date', 'after:now'],
        ];
    }
}
