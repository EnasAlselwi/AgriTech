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
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class Esp32DeviceController extends Controller
{
    public function __construct(
        private readonly Esp32AuthService $esp32Auth,
    ) {}

    public function farmerIndex(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Esp32Device::class);

        $user = $request->user();
        $query = Esp32Device::query()
            ->with(['sensors.field'])
            ->withCount([
                'sensors',
                'deviceKeys as active_keys_count' => fn ($q) => $q
                    ->where('revoked', false)
                    ->where(fn ($sub) => $sub->whereNull('expires_at')->orWhere('expires_at', '>', Carbon::now())),
            ])
            ->orderBy('device_id');

        if ($user->isFarmer()) {
            $farmerId = $user->farmer()->firstOrFail()->farmer_id;
            $query->where(function ($q) use ($farmerId): void {
                $q->where('farmer_id', $farmerId)
                    ->orWhereHas('sensors.field.farm', fn ($sub) => $sub->where('farmer_id', $farmerId));
            });
        }

        return response()->json([
            'success' => true,
            'data' => $query->get(),
        ]);
    }

    public function storeOwned(Request $request): JsonResponse
    {
        Gate::authorize('create', Esp32Device::class);

        $validated = $request->validate([
            'device_code' => ['nullable', 'sometimes', 'string', 'max:100', 'unique:esp32_devices,device_code'],
            'device_name' => ['nullable', 'string', 'max:150'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'retired'])],
            'firmware_version' => ['nullable', 'string', 'max:64'],
        ]);

        if (empty(trim((string) ($validated['device_code'] ?? '')))) {
            do {
                $code = 'ESP32-'.strtoupper(Str::random(6));
            } while (Esp32Device::query()->where('device_code', $code)->exists());
            $validated['device_code'] = $code;
        } else {
            $validated['device_code'] = strtoupper(trim((string) $validated['device_code']));
        }

        $user = $request->user();
        $farmerId = $user->isFarmer() ? $user->farmer()->firstOrFail()->farmer_id : null;

        $device = Esp32Device::query()->create([
            ...$validated,
            'farmer_id' => $farmerId,
            'status' => $validated['status'] ?? 'active',
            'connection_state' => 'not_connected',
        ]);

        return response()->json([
            'success' => true,
            'data' => $device->load('sensors.field'),
        ], 201);
    }

    public function showOwned(Esp32Device $device): JsonResponse
    {
        Gate::authorize('view', $device);

        $device->load(['sensors.field.farm', 'sensors.latestReading']);
        $activeKeyCount = $device->deviceKeys()
            ->where('revoked', false)
            ->where(fn ($q) => $q->whereNull('expires_at')->orWhere('expires_at', '>', Carbon::now()))
            ->count();

        return response()->json([
            'success' => true,
            'data' => [
                ...$device->toArray(),
                'active_keys_count' => $activeKeyCount,
            ],
        ]);
    }

    public function updateOwned(Request $request, Esp32Device $device): JsonResponse
    {
        Gate::authorize('update', $device);

        $validated = $request->validate([
            'device_name' => ['sometimes', 'nullable', 'string', 'max:150'],
            'status' => ['sometimes', 'string', Rule::in(['active', 'inactive', 'maintenance', 'retired'])],
            'firmware_version' => ['sometimes', 'nullable', 'string', 'max:64'],
        ]);

        $device->fill($validated);
        $device->save();

        return response()->json([
            'success' => true,
            'data' => $device->refresh()->load('sensors.field'),
        ]);
    }

    public function status(Esp32Device $device): JsonResponse
    {
        Gate::authorize('view', $device);

        $sensors = $device->sensors()->get(['sensor_id', 'serial_number', 'sensor_type', 'status', 'last_seen_at']);
        $sensorIds = $sensors->pluck('sensor_id');
        $activeKeysQuery = $device->deviceKeys()
            ->where('revoked', false)
            ->where(fn ($q) => $q->whereNull('expires_at')->orWhere('expires_at', '>', Carbon::now()));
        $hasActiveKey = (clone $activeKeysQuery)->exists();
        $hasConfirmedKey = (clone $activeKeysQuery)->whereNotNull('last_used_at')->exists();
        $hasPendingKey = (clone $activeKeysQuery)->whereNull('last_used_at')->exists();

        $readingsQuery = \App\Models\SensorReading::query()->whereIn('sensor_id', $sensorIds);
        $readingsCount = $sensorIds->isEmpty() ? 0 : (clone $readingsQuery)->count();
        $lastReadingAt = $sensorIds->isEmpty()
            ? null
            : (clone $readingsQuery)->orderByDesc('reading_timestamp')->value('reading_timestamp');

        return response()->json([
            'success' => true,
            'data' => [
                'device_id' => $device->device_id,
                'device_code' => $device->device_code,
                'device_name' => $device->device_name,
                'status' => $device->status,
                'effective_connection_state' => $device->effective_connection_state,
                'last_seen_at' => $device->last_seen_at?->toISOString(),
                'firmware_version' => $device->firmware_version,
                'has_active_key' => $hasActiveKey,
                'has_confirmed_key' => $hasConfirmedKey,
                'has_pending_key' => $hasPendingKey,
                'sensor_count' => $sensors->count(),
                'connected_sensor_count' => $sensors->filter(fn ($s) => $s->effective_connection_state === 'connected')->count(),
                'readings_count' => $readingsCount,
                'last_reading_at' => $lastReadingAt ? Carbon::parse((string) $lastReadingAt)->toISOString() : null,
                'server_time' => Carbon::now()->toISOString(),
            ],
        ]);
    }

    /**
     * Allows a farmer owning this ESP32 board (or admin) to issue a fresh X-Device-Key
     * for BLE provisioning. Existing active keys remain usable until the ESP32 successfully
     * authenticates with the new key (unless revoke_previous=true is explicitly passed).
     */
    public function provisionKey(Request $request, Esp32Device $device): JsonResponse
    {
        Gate::authorize('update', $device);

        $validated = $request->validate([
            'expires_at' => ['nullable', 'date', 'after:now'],
            'revoke_previous' => ['sometimes', 'boolean'],
        ]);

        $expiresAt = isset($validated['expires_at'])
            ? Carbon::parse((string) $validated['expires_at'])
            : null;
        $revokePrevious = $request->boolean('revoke_previous', false);

        $issued = $this->esp32Auth->provisionKeyForOwner($request->user(), $device, $expiresAt, $revokePrevious);

        return response()->json([
            'success' => true,
            'message' => $issued['rotation_pending']
                ? 'ESP32 board key provisioned safely. Previous active key remains valid until the board authenticates with this new key.'
                : 'ESP32 board key provisioned. Transfer this key to your ESP32 board over BLE; it will not be shown again.',
            'data' => [
                'key_id' => $issued['device_key']->key_id,
                'device_id' => $issued['device_key']->device_id,
                'plain_key' => $issued['plain_key'],
                'issued_at' => $issued['device_key']->issued_at?->toISOString(),
                'expires_at' => $issued['device_key']->expires_at?->toISOString(),
                'revoked' => $issued['device_key']->revoked,
                'rotation_pending' => $issued['rotation_pending'],
                'revoked_previous_count' => $issued['revoked_count'],
            ],
        ], 201);
    }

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

    public function rotateKey(IssueDeviceKeyRequest $request, Esp32Device $device): JsonResponse
    {
        Gate::authorize('admin');

        $expiresAt = $request->validated('expires_at')
            ? Carbon::parse($request->validated('expires_at'))
            : null;
        $revokePrevious = $request->boolean('revoke_previous', true);

        $rotated = $this->esp32Auth->rotateKey($request->user(), $device, $expiresAt, $revokePrevious);

        return response()->json([
            'success' => true,
            'message' => 'ESP32 board key rotated. Store this plain key securely; it will not be shown again.',
            'data' => [
                'key_id' => $rotated['device_key']->key_id,
                'device_id' => $rotated['device_key']->device_id,
                'plain_key' => $rotated['plain_key'],
                'issued_at' => $rotated['device_key']->issued_at?->toISOString(),
                'expires_at' => $rotated['device_key']->expires_at?->toISOString(),
                'revoked' => $rotated['device_key']->revoked,
                'revoked_previous_count' => $rotated['revoked_count'],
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
