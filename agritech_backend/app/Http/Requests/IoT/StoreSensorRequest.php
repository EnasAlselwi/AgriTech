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

    public function rules(): array
    {
        return [
            'device_id' => ['required', 'integer', 'exists:esp32_devices,device_id'],
            'serial_number' => ['required', 'string', 'max:100', 'unique:sensors,serial_number'],
            'sensor_type' => ['required', 'string', 'max:100'],
            'description' => ['nullable', 'string'],
            'unit_of_measure' => ['required', 'string', 'max:50'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'error'])],
            'installation_date' => ['nullable', 'date'],
        ];
    }
}
