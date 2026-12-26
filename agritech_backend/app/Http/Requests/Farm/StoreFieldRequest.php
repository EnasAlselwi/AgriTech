<?php

namespace App\Http\Requests\Farm;

use App\Models\Field;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreFieldRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FarmPolicy on parent farm
    }

    public function rules(): array
    {
        $farmId = $this->route('farm')?->farm_id;
        $clientEventId = trim((string) $this->input('client_event_id', ''));
        $uniqueFieldNameRule = Rule::unique('fields', 'field_name')->where('farm_id', $farmId);

        // Allow idempotent retries with the same client_event_id to reach FieldController::store
        // so identical retries return 200 deduplicated and mismatches return 409 instead of 422.
        if ($clientEventId !== '' && $farmId !== null) {
            $existingFieldId = Field::query()
                ->where('client_event_id', $clientEventId)
                ->where('farm_id', $farmId)
                ->value('field_id');
            if ($existingFieldId !== null) {
                $uniqueFieldNameRule = $uniqueFieldNameRule->ignore($existingFieldId, 'field_id');
            }
        }

        return [
            'field_name' => [
                'required',
                'string',
                'max:150',
                $uniqueFieldNameRule,
            ],
            'area_value' => ['nullable', 'required_with:area_unit', 'numeric', 'gt:0'],
            'area_unit' => ['nullable', 'required_with:area_value', 'string', Rule::in(['m2', 'hectare', 'acre'])],
            'crop_type' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }
}
