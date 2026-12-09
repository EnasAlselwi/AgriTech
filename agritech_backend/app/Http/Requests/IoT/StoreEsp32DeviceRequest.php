<?php

namespace App\Http\Requests\IoT;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreEsp32DeviceRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->isAdmin() === true;
    }

    public function rules(): array
    {
        return [
            'device_code' => ['required', 'string', 'max:100', 'unique:esp32_devices,device_code'],
            'device_name' => ['nullable', 'string', 'max:150'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'retired'])],
        ];
    }
}
