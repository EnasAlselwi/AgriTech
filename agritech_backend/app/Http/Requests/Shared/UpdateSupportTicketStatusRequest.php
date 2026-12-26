<?php

namespace App\Http\Requests\Shared;

use App\Models\SupportTicket;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateSupportTicketStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    protected function prepareForValidation(): void
    {
        if (! $this->has('ticket_status') && $this->has('status')) {
            $this->merge([
                'ticket_status' => trim((string) $this->input('status')),
            ]);
        }
    }

    public function rules(): array
    {
        return [
            'ticket_status' => [
                'required',
                'string',
                Rule::in(SupportTicket::ALLOWED_STATUSES),
            ],
        ];
    }
}
