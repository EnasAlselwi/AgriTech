<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\IoT\IssueDeviceKeyRequest;
use App\Http\Requests\IoT\StoreEsp32DeviceRequest;
use App\Models\DeviceKey;
use App\Models\Esp32Device;
use App\Services\Esp32AuthService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class Esp32DeviceController extends Controller
{
    public function __construct(
        private readonly Esp32AuthService $esp32Auth,
    ) {}

    public function index(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => Esp32Device::query()->with(['sensors', 'deviceKeys'])->orderBy('device_id')->get(),
        ]);
    }

    public function store(StoreEsp32DeviceRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $device = Esp32Device::query()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $device,
        ], 201);
    }

    public function update(Request $request, Esp32Device $device): JsonResponse
    {
        Gate::authorize('admin');

        $validated = $request->validate([
            'device_name' => ['sometimes', 'nullable', 'string', 'max:150'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'retired'])],
        ]);

        $device->fill($validated);
        $device->save();

        return response()->json([
            'success' => true,
            'data' => $device->refresh()->load(['sensors', 'deviceKeys']),
        ]);
    }

    public function issueKey(IssueDeviceKeyRequest $request, Esp32Device $device): JsonResponse
    {
        Gate::authorize('admin');

        $expiresAt = $request->validated('expires_at')
            ? Carbon::parse($request->validated('expires_at'))
            : null;

        $issued = $this->esp32Auth->issueKey($request->user(), $device, $expiresAt);

        return response()->json([
            'success' => true,
            'message' => 'ESP32 board key issued. Store this plain key securely; it will not be shown again.',
            'data' => [
                'key_id' => $issued['device_key']->key_id,
                'device_id' => $issued['device_key']->device_id,
                'plain_key' => $issued['plain_key'],
                'issued_at' => $issued['device_key']->issued_at?->toISOString(),
                'expires_at' => $issued['device_key']->expires_at?->toISOString(),
                'revoked' => $issued['device_key']->revoked,
            ],
        ], 201);
    }

    public function revokeKey(DeviceKey $deviceKey): JsonResponse
    {
        Gate::authorize('admin');

        $revoked = $this->esp32Auth->revokeKey(request()->user(), $deviceKey);

        return response()->json([
            'success' => true,
            'message' => 'ESP32 board key revoked.',
            'data' => $revoked,
        ]);
    }
}
