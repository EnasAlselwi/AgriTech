<?php

namespace App\Http\Requests\Shared;

use App\Models\SupportTicket;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreSupportTicketRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    protected function prepareForValidation(): void
    {
        $category = $this->input('category', $this->input('issue_type'));
        $description = $this->input('description', $this->input('issue_details'));
        $subject = $this->input('subject');

        $merged = [];
        if ($category !== null) {
            $merged['issue_type'] = trim((string) $category);
            $merged['category'] = trim((string) $category);
        }
        if ($description !== null) {
            $trimmedDesc = trim((string) $description);
            $merged['issue_details'] = $trimmedDesc;
            $merged['description'] = $trimmedDesc;
        }
        if ($subject !== null) {
            $merged['subject'] = trim((string) $subject);
        } elseif ($description !== null && trim((string) $description) !== '') {
            // Legacy clients sending only issue_type + issue_details get a safe derived subject
            $cleanDesc = trim((string) $description);
            $merged['subject'] = mb_strlen($cleanDesc) > 60
                ? mb_substr($cleanDesc, 0, 60)
                : $cleanDesc;
        }
        if ($this->has('preferred_contact')) {
            $merged['preferred_contact'] = strtolower(trim((string) $this->input('preferred_contact')));
        }
        if ($this->has('priority')) {
            $merged['priority'] = strtolower(trim((string) $this->input('priority')));
        }
        if ($this->has('client_event_id')) {
            $evt = trim((string) $this->input('client_event_id'));
            $merged['client_event_id'] = $evt !== '' ? $evt : null;
        }

        if ($merged !== []) {
            $this->merge($merged);
        }
    }

    public function rules(): array
    {
        return [
            'issue_type' => [
                'required',
                'string',
                Rule::in(SupportTicket::ALLOWED_CATEGORIES),
            ],
            'subject' => ['required', 'string', 'min:3', 'max:180'],
            'issue_details' => ['required', 'string', 'min:5', 'max:3000'],
            'preferred_contact' => ['nullable', 'string', Rule::in(['email', 'phone'])],
            'priority' => ['nullable', 'string', Rule::in(SupportTicket::ALLOWED_PRIORITIES)],
            'client_event_id' => ['nullable', 'string', 'max:100'],
        ];
    }

    public function messages(): array
    {
        return [
            'issue_type.required' => 'Please select a support category.',
            'issue_type.in' => 'The selected support category is invalid.',
            'subject.required' => 'Please enter a subject for your request.',
            'subject.min' => 'Subject must be at least 3 characters.',
            'issue_details.required' => 'Please provide a detailed description.',
            'issue_details.min' => 'Description must be at least 5 characters.',
            'preferred_contact.in' => 'Preferred contact must be email or phone.',
        ];
    }
}
