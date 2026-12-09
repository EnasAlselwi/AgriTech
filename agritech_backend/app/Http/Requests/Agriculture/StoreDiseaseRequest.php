<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;

class StoreDiseaseRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'name_ar' => ['required', 'string', 'max:150'],
            'name_en' => ['nullable', 'string', 'max:150'],
            'scientific_name' => ['nullable', 'string', 'max:150'],
            'description' => ['nullable', 'string'],
            'reference_id' => ['nullable', 'integer', 'exists:agricultural_references,reference_id'],
        ];
    }
}
