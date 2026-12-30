<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;

class IngestSensorReadingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // Authenticated via X-Device-Key in controller
    }

    public function rules(): array
    {
        return [
            'serial_number' => ['required', 'string', 'max:100'],
            'client_event_id' => ['nullable', 'string', 'max:120'],
            'temperature' => ['nullable', 'numeric'],
            'temperature_c' => ['nullable', 'numeric'],
            'air_humidity' => ['nullable', 'numeric'],
            'air_humidity_percent' => ['nullable', 'numeric'],
            'soil_humidity' => ['nullable', 'numeric'],
            'soil_moisture_raw_adc' => ['nullable', 'integer', 'min:0', 'max:4095'],
            'reading_timestamp' => ['nullable', 'date'],
            'recorded_at' => ['nullable', 'date'],
            'firmware_version' => ['nullable', 'string', 'max:64'],
        ];
    }
}
