<?php

namespace App\Http\Requests\Farm;

use App\Models\CropVariety;
use App\Models\Field;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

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

        // السماح بإعادة إرسال نفس الطلب مع نفس client_event_id ليصل إلى FieldController
        // فيُعيد 200 deduplicated أو 409 عند اختلاف الحمولة بدلاً من 422 المبكر.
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
            'crop_id' => [
                'nullable',
                'integer',
                Rule::exists('crops', 'crop_id')->where('is_active', true),
            ],
            'variety_id' => [
                'nullable',
                'integer',
                Rule::exists('crop_varieties', 'variety_id')->where('is_active', true),
            ],
            'crop_type' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            $cropId = $this->input('crop_id');
            $varietyId = $this->input('variety_id');

            if ($varietyId !== null && $varietyId !== '') {
                if ($cropId === null || $cropId === '') {
                    $validator->errors()->add(
                        'crop_id',
                        'crop_id is required when variety_id is provided.'
                    );

                    return;
                }

                $matchesCrop = CropVariety::query()
                    ->where('variety_id', (int) $varietyId)
                    ->where('crop_id', (int) $cropId)
                    ->exists();

                if (! $matchesCrop) {
                    $validator->errors()->add(
                        'variety_id',
                        'The selected crop variety does not belong to the selected crop.'
                    );
                }
            }
        });
    }
}
