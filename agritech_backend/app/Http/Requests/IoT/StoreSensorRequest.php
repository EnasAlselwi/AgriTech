<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreSensorRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by FieldPolicy in controller
    }

    protected function prepareForValidation(): void
    {
        if (is_string($this->input('serial_number'))) {
            $normalized = strtoupper((string) preg_replace('/[\s_]+/', '-', trim($this->input('serial_number'))));
            $this->merge(['serial_number' => $normalized]);
        }
    }

    public function rules(): array
    {
        return [
            'device_id' => ['required', 'integer', 'exists:esp32_devices,device_id'],
            'serial_number' => [
                'required',
                'string',
                'max:100',
                'regex:/^[A-Z0-9]+(-[A-Z0-9]+)*$/',
                'unique:sensors,serial_number',
            ],
            'sensor_type' => ['required', 'string', 'max:100'],
            'description' => ['nullable', 'string'],
            'unit_of_measure' => ['required', 'string', 'max:50'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'error'])],
            'installation_date' => ['nullable', 'date'],
        ];
    }
}
