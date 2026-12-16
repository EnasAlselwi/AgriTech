<?php

namespace App\Http\Requests\Farm;

use App\Models\District;
use App\Models\Farm;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class UpdateFarmRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FarmPolicy in controller
    }

    public function rules(): array
    {
        return [
            'farm_name' => ['sometimes', 'string', 'max:150'],
            'governorate_id' => [
                'sometimes',
                'nullable',
                'integer',
                Rule::exists('governorates', 'governorate_id')->where('is_active', true),
            ],
            'district_id' => [
                'sometimes',
                'nullable',
                'integer',
                Rule::exists('districts', 'district_id')->where('is_active', true),
            ],
            'governorate' => ['sometimes', 'string', 'max:100'],
            'district' => ['sometimes', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'image' => ['nullable', 'file', 'image', 'mimes:jpeg,png,jpg,webp', 'max:5120'],
            'remove_image' => ['nullable', 'boolean'],
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            /** @var Farm|null $farm */
            $farm = $this->route('farm');

            $govProvided = $this->has('governorate_id');
            $distProvided = $this->has('district_id');

            if (! $govProvided && ! $distProvided) {
                return;
            }

            $effectiveGovId = $govProvided
                ? ($this->filled('governorate_id') ? (int) $this->input('governorate_id') : null)
                : $farm?->governorate_id;

            $effectiveDistId = $distProvided
                ? ($this->filled('district_id') ? (int) $this->input('district_id') : null)
                : $farm?->district_id;

            if ($effectiveDistId !== null) {
                if ($effectiveGovId === null) {
                    $validator->errors()->add(
                        'governorate_id',
                        'governorate_id is required when district_id is set.'
                    );

                    return;
                }

                $matchesParent = District::query()
                    ->where('district_id', $effectiveDistId)
                    ->where('governorate_id', $effectiveGovId)
                    ->exists();

                if (! $matchesParent) {
                    $validator->errors()->add(
                        'district_id',
                        'The selected district does not belong to the selected governorate.'
                    );
                }
            }
        });
    }
}
