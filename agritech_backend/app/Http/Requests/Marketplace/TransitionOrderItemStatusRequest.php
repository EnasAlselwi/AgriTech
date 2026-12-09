<?php

namespace App\Http\Requests\Marketplace;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class TransitionOrderItemStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null; // Detailed role & ownership enforced by ReservationOrderService
    }

    public function rules(): array
    {
        return [
            'item_status' => ['required', 'string', Rule::in(['pending', 'confirmed', 'completed', 'cancelled', 'expired'])],
        ];
    }
}
