<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateSensorRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Enforced by SensorPolicy in controller
    }

    public function rules(): array
    {
        $sensorId = $this->route('sensor')?->sensor_id;

        return [
            'field_id' => ['sometimes', 'integer', 'exists:fields,field_id'],
            'device_id' => ['sometimes', 'integer', 'exists:esp32_devices,device_id'],
            'serial_number' => ['sometimes', 'string', 'max:100', Rule::unique('sensors', 'serial_number')->ignore($sensorId, 'sensor_id')],
            'sensor_type' => ['sometimes', 'string', 'max:100'],
            'description' => ['nullable', 'string'],
            'unit_of_measure' => ['sometimes', 'string', 'max:50'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'error'])],
            'installation_date' => ['nullable', 'date'],
        ];
    }
}
