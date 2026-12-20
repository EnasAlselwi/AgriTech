<?php

namespace App\Http\Requests\Farm;

use App\Models\District;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class StoreFarmRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isFarmer() === true;
    }

    public function rules(): array
    {
        return [
            'farm_name' => ['required', 'string', 'max:150'],
            'governorate_id' => [
                'nullable',
                'integer',
                Rule::exists('governorates', 'governorate_id')->where('is_active', true),
            ],
            'district_id' => [
                'nullable',
                'integer',
                Rule::exists('districts', 'district_id')->where('is_active', true),
            ],
            'governorate' => ['required_without:governorate_id', 'nullable', 'string', 'max:100'],
            'district' => ['required_without:district_id', 'nullable', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
            'image' => ['nullable', 'file', 'image', 'mimes:jpeg,png,jpg,webp', 'max:5120'],
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            $govId = $this->input('governorate_id');
            $distId = $this->input('district_id');

            if ($distId !== null && $distId !== '') {
                if ($govId === null || $govId === '') {
                    $validator->errors()->add(
                        'governorate_id',
                        'governorate_id is required when district_id is provided.'
                    );

                    return;
                }

                $matchesParent = District::query()
                    ->where('district_id', (int) $distId)
                    ->where('governorate_id', (int) $govId)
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
