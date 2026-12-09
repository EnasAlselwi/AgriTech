<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ModerateProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'publication_status' => ['required', 'string', Rule::in(['approved', 'rejected', 'suspended'])],
            'moderation_note' => ['nullable', 'string', 'max:500'],
        ];
    }
}
