<?php

namespace App\Http\Requests\Agriculture;

use Illuminate\Foundation\Http\FormRequest;

class StoreDiagnosisRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isFarmer() === true;
    }

    public function rules(): array
    {
        return [
            'farm_id' => ['required', 'integer', 'exists:farms,farm_id'],
            'disease_id' => ['nullable', 'integer', 'exists:diseases,disease_id'],
            'detected_at' => ['nullable', 'date'],
            'confidence_score' => ['required', 'numeric', 'between:0,1'],
            'image' => ['nullable', 'image', 'mimes:jpeg,jpg,png,webp', 'max:5120'],
            // تقييد الرابط ليقبل بروتوكول http/https أو مسار التخزين المحلي فقط
            'image_url' => ['nullable', 'string', 'max:500', 'regex:/^(https?:\/\/|\/storage\/)/i'],
            'client_event_id' => ['nullable', 'string', 'max:120'],
            'predicted_label' => ['nullable', 'string', 'max:150'],
            'model_version' => ['nullable', 'string', 'max:80'],
        ];
    }
}
