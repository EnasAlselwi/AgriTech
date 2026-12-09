<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreTreatmentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'treatment_name' => ['required', 'string', 'max:150'],
            'treatment_type' => ['required', 'string', Rule::in(['chemical', 'organic', 'biological', 'preventive', 'cultural'])],
            'reference_id' => ['nullable', 'integer', 'exists:agricultural_references,reference_id'],
            'disease_ids' => ['sometimes', 'array'],
            'disease_ids.*' => ['integer', 'exists:diseases,disease_id'],
        ];
    }
}
