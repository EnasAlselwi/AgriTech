<?php

namespace App\Http\Requests\Farm;

use App\Models\CropVariety;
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

        return [
            'field_name' => [
                'required',
                'string',
                'max:150',
                Rule::unique('fields', 'field_name')->where('farm_id', $farmId),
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
