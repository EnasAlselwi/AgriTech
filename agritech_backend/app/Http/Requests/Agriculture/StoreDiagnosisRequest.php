<?php

namespace App\Http\Requests\Agriculture;

use App\Services\DiseaseLabelResolver;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreDiagnosisRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isFarmer() === true;
    }

    public function rules(): array
    {
        $hasExplicitDiseaseId = $this->filled('disease_id');

        return [
            'farm_id' => ['required', 'integer', 'exists:farms,farm_id'],
            'disease_id' => ['nullable', 'integer', 'exists:diseases,disease_id'],
            'detected_at' => ['nullable', 'date'],
            'confidence_score' => ['required', 'numeric', 'between:0,1'],
            'gatekeeper_score' => ['nullable', 'numeric', 'between:0,1'],
            'image' => ['nullable', 'file', 'image', 'mimes:jpeg,jpg,png,webp', 'max:5120'],
            'image_url' => ['nullable', 'string', 'max:500'],
            'client_event_id' => ['nullable', 'string', 'max:120'],
            'predicted_label' => $hasExplicitDiseaseId
                ? ['nullable', 'string', 'max:150']
                : ['required', 'string', Rule::in(DiseaseLabelResolver::VALID_LABELS)],
            'model_version' => ['nullable', 'string', 'max:80'],
            'probabilities_json' => ['nullable'],
        ];
    }
}
