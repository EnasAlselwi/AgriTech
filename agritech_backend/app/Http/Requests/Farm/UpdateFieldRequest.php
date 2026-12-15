<?php

namespace App\Http\Requests\Farm;

use App\Models\CropVariety;
use App\Models\Field;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class UpdateFieldRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FieldPolicy in controller
    }

    public function rules(): array
    {
        /** @var Field|null $field */
        $field = $this->route('field');

        return [
            'field_name' => [
                'sometimes',
                'string',
                'max:150',
                Rule::unique('fields', 'field_name')
                    ->where('farm_id', $field?->farm_id)
                    ->ignore($field?->field_id, 'field_id'),
            ],
            'area_value' => ['nullable', 'required_with:area_unit', 'numeric', 'gt:0'],
            'area_unit' => ['nullable', 'required_with:area_value', 'string', Rule::in(['m2', 'hectare', 'acre'])],
            'crop_id' => [
                'sometimes',
                'nullable',
                'integer',
                Rule::exists('crops', 'crop_id')->where('is_active', true),
            ],
            'variety_id' => [
                'sometimes',
                'nullable',
                'integer',
                Rule::exists('crop_varieties', 'variety_id')->where('is_active', true),
            ],
            'crop_type' => ['nullable', 'string', 'max:100'],
            'notes' => ['nullable', 'string'],
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            /** @var Field|null $field */
            $field = $this->route('field');

            $cropProvided = $this->has('crop_id');
            $varietyProvided = $this->has('variety_id');

            if (! $cropProvided && ! $varietyProvided) {
                return;
            }

            $effectiveCropId = $cropProvided
                ? ($this->filled('crop_id') ? (int) $this->input('crop_id') : null)
                : $field?->crop_id;

            $effectiveVarietyId = $varietyProvided
                ? ($this->filled('variety_id') ? (int) $this->input('variety_id') : null)
                : $field?->variety_id;

            if ($effectiveVarietyId !== null) {
                if ($effectiveCropId === null) {
                    $validator->errors()->add(
                        'crop_id',
                        'crop_id is required when variety_id is set.'
                    );

                    return;
                }

                $matchesCrop = CropVariety::query()
                    ->where('variety_id', $effectiveVarietyId)
                    ->where('crop_id', $effectiveCropId)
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
