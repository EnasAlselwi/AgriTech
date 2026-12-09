<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreReferenceRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'title' => ['required', 'string', 'max:255'],
            'publisher' => ['nullable', 'string', 'max:150'],
            'source_url' => ['nullable', 'url', 'max:500'],
            'publication_year' => ['nullable', 'integer', 'between:1900,2200'],
            'reference_type' => ['required', 'string', Rule::in(['disease', 'treatment', 'general'])],
            'notes' => ['nullable', 'string'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }
}
