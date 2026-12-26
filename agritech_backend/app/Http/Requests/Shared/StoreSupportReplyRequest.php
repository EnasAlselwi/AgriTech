<?php

namespace App\Http\Requests\Shared;

use App\Models\SupportTicket;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreSupportReplyRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    protected function prepareForValidation(): void
    {
        $merged = [];
        if ($this->has('message')) {
            $merged['message'] = trim((string) $this->input('message'));
        }
        if ($this->has('client_event_id')) {
            $evt = trim((string) $this->input('client_event_id'));
            $merged['client_event_id'] = $evt !== '' ? $evt : null;
        }
        if ($this->has('status')) {
            $merged['status'] = trim((string) $this->input('status'));
        }
        if ($merged !== []) {
            $this->merge($merged);
        }
    }

    public function rules(): array
    {
        return [
            'message' => ['required', 'string', 'min:1', 'max:3000'],
            'client_event_id' => ['nullable', 'string', 'max:100'],
            'status' => ['nullable', 'string', Rule::in(SupportTicket::ALLOWED_STATUSES)],
            'request_more_info' => ['nullable', 'boolean'],
        ];
    }
}
