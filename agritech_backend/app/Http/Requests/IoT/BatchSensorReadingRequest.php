<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;

class BatchSensorReadingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Authenticated via X-Device-Key in controller
    }

    public function rules(): array
    {
        return [
            'readings' => ['required', 'array', 'min:1', 'max:200'],
            'readings.*.serial_number' => ['required', 'string', 'max:100'],
            'readings.*.client_event_id' => ['nullable', 'string', 'max:120'],
            'readings.*.temperature' => ['nullable', 'numeric'],
            'readings.*.air_humidity' => ['nullable', 'numeric'],
            'readings.*.soil_humidity' => ['nullable', 'numeric'],
            'readings.*.reading_timestamp' => ['nullable', 'date'],
        ];
    }
}
