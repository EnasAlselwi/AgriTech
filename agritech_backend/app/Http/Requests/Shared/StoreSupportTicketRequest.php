<?php

namespace App\Http\Requests\Shared;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreSupportTicketRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function rules(): array
    {
        return [
            'issue_type' => [
                'required',
                'string',
                Rule::in([
                    'technical',
                    'account',
                    'sensor',
                    'farm_management',
                    'marketplace',
                    'product',
                    'reservation_order',
                    'other',
                ]),
            ],
            'issue_details' => ['required', 'string', 'max:2000'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }
}
