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
            'air_humidity' => ['nullable', 'numeric'],
            'soil_humidity' => ['nullable', 'numeric'],
            'reading_timestamp' => ['nullable', 'date'],
        ];
    }
}
