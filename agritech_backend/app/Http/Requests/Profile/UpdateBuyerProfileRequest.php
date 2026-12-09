<?php

namespace App\Http\Requests\Profile;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateBuyerProfileRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isBuyer() === true;
    }

    public function rules(): array
    {
        return [
            'buyer_name' => ['sometimes', 'string', 'max:150'],
            'profile_status' => ['sometimes', 'string', Rule::in(['incomplete', 'complete'])],
        ];
    }
}
