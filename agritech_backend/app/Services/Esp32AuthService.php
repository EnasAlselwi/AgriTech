<?php

namespace App\Services;

use App\Models\DeviceKey;
use App\Models\Esp32Device;
use App\Models\Sensor;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class Esp32AuthService
{
    /**
     * Issue a new board-level credential. Returns the plain key once and stores only its SHA-256 hash.
     * Supports overlapping active keys for controlled rotation grace periods.
     *
     * @return array{device_key: DeviceKey, plain_key: string}
     */
    public function issueKey(User $admin, Esp32Device $device, ?Carbon $expiresAt = null): array
    {
        if (! $admin->isAdmin()) {
            throw new AuthorizationException('Only administrators may issue ESP32 device keys.');
        }

        $plainKey = 'esp32_'.Str::random(48);
        $now = Carbon::now();

        $deviceKey = DeviceKey::query()->create([
            'device_id' => $device->device_id,
            'key_hash' => hash('sha256', $plainKey),
            'issued_at' => $now->toDateTimeString(),
            'expires_at' => $expiresAt?->toDateTimeString(),
            'revoked' => false,
        ]);

        return [
            'device_key' => $deviceKey,
            'plain_key' => $plainKey,
        ];
    }

    /**
     * Rotate board credentials: issues a fresh key and optionally revokes prior active keys.
     *
     * @return array{device_key: DeviceKey, plain_key: string, revoked_count: int}
     */
    public function rotateKey(
        User $admin,
        Esp32Device $device,
        ?Carbon $expiresAt = null,
        bool $revokePrevious = true
    ): array {
        if (! $admin->isAdmin()) {
            throw new AuthorizationException('Only administrators may rotate ESP32 device keys.');
        }

        return DB::transaction(function () use ($device, $expiresAt, $revokePrevious): array {
            $revokedCount = 0;
            if ($revokePrevious) {
                $revokedCount = DeviceKey::query()
                    ->where('device_id', $device->device_id)
                    ->where('revoked', false)
                    ->update([
                        'revoked' => true,
                        'revoked_at' => Carbon::now()->toDateTimeString(),
                    ]);
            }

            $issued = $this->createDeviceKeyRecord($device, $expiresAt);

            return [
                'device_key' => $issued['device_key'],
                'plain_key' => $issued['plain_key'],
                'revoked_count' => $revokedCount,
            ];
        });
    }

    /**
     * Issue a device key for an authenticated farmer owning the board (or admin).
     *
     * By default ($revokePrevious = false), previously active keys remain valid
     * while BLE provisioning is pending. The new key is flagged so older active
     * keys are revoked atomically only AFTER the ESP32 successfully authenticates
     * with the new key for the first time.
     *
     * @return array{device_key: DeviceKey, plain_key: string, revoked_count: int, rotation_pending: bool}
     */
    public function provisionKeyForOwner(
        User $actor,
        Esp32Device $device,
        ?Carbon $expiresAt = null,
        bool $revokePrevious = false
    ): array {
        $isOwnerFarmer = $actor->isFarmer()
            && $actor->farmer !== null
            && (int) $device->farmer_id === (int) $actor->farmer->farmer_id;

        if (! $actor->isAdmin() && ! $isOwnerFarmer) {
            throw new AuthorizationException('You do not own this ESP32 device.');
        }

        return DB::transaction(function () use ($device, $expiresAt, $revokePrevious): array {
            $revokedCount = 0;
            $hasExistingActive = DeviceKey::query()
                ->where('device_id', $device->device_id)
                ->where('revoked', false)
                ->where(fn ($q) => $q->whereNull('expires_at')->orWhere('expires_at', '>', Carbon::now()))
                ->exists();

            if ($revokePrevious) {
                $revokedCount = DeviceKey::query()
                    ->where('device_id', $device->device_id)
                    ->where('revoked', false)
                    ->update([
                        'revoked' => true,
                        'revoke_others_on_first_use' => false,
                        'revoked_at' => Carbon::now()->toDateTimeString(),
                    ]);
            }

            $issued = $this->createDeviceKeyRecord(
                $device,
                $expiresAt,
                revokeOthersOnFirstUse: ! $revokePrevious && $hasExistingActive
            );

            return [
                'device_key' => $issued['device_key'],
                'plain_key' => $issued['plain_key'],
                'revoked_count' => $revokedCount,
                'rotation_pending' => ! $revokePrevious && $hasExistingActive,
            ];
        });
    }

    /**
     * @return array{device_key: DeviceKey, plain_key: string}
     */
    private function createDeviceKeyRecord(
        Esp32Device $device,
        ?Carbon $expiresAt = null,
        bool $revokeOthersOnFirstUse = false
    ): array {
        $plainKey = 'esp32_'.Str::random(48);
        $now = Carbon::now();

        $deviceKey = DeviceKey::query()->create([
            'device_id' => $device->device_id,
            'key_hash' => hash('sha256', $plainKey),
            'issued_at' => $now->toDateTimeString(),
            'expires_at' => $expiresAt?->toDateTimeString(),
            'revoked' => false,
            'revoke_others_on_first_use' => $revokeOthersOnFirstUse,
        ]);

        return [
            'device_key' => $deviceKey,
            'plain_key' => $plainKey,
        ];
    }

    public function revokeKey(User $admin, DeviceKey $key): DeviceKey
    {
        if (! $admin->isAdmin()) {
            throw new AuthorizationException('Only administrators may revoke ESP32 device keys.');
        }

        $key->revoked = true;
        $key->revoked_at = Carbon::now();
        $key->save();

        return $key->refresh();
    }

    /**
     * Validate a board-level X-Device-Key once (for heartbeat or batch ingestion).
     *
     * @return array{device: Esp32Device, device_key: DeviceKey}
     */
    public function authenticateDevice(string $plainKey): array
    {
        $hash = hash('sha256', $plainKey);

        $deviceKey = DeviceKey::query()
            ->with('device')
            ->where('key_hash', $hash)
            ->first();

        if (! $deviceKey || $deviceKey->revoked) {
            throw new AuthorizationException('Invalid or revoked ESP32 device key.');
        }

        if ($deviceKey->expires_at !== null && $deviceKey->expires_at->lte(Carbon::now())) {
            throw new AuthorizationException('ESP32 device key has expired.');
        }

        $device = $deviceKey->device;

        if (! $device || $device->status !== 'active') {
            throw new AuthorizationException('ESP32 board is not active.');
        }

        $now = Carbon::now();
        $shouldRevokeOthers = $deviceKey->last_used_at === null
            && (bool) $deviceKey->revoke_others_on_first_use;

        DB::transaction(function () use ($deviceKey, $device, $now, $shouldRevokeOthers): void {
            $deviceKey->last_used_at = $now;
            if ($shouldRevokeOthers) {
                $deviceKey->revoke_others_on_first_use = false;
                DeviceKey::query()
                    ->where('device_id', $device->device_id)
                    ->where('key_id', '!=', $deviceKey->key_id)
                    ->where('revoked', false)
                    ->update([
                        'revoked' => true,
                        'revoke_others_on_first_use' => false,
                        'revoked_at' => $now->toDateTimeString(),
                    ]);
            }
            $deviceKey->save();

            $device->last_seen_at = $now;
            $device->connection_state = 'connected';
            $device->save();
        });

        return [
            'device' => $device,
            'device_key' => $deviceKey,
        ];
    }

    /**
     * Resolve and verify an active sensor owned by an already-authenticated ESP32 board.
     */
    public function resolveDeviceSensor(Esp32Device $device, string $sensorSerialNumber): Sensor
    {
        $sensor = Sensor::query()
            ->where('serial_number', $sensorSerialNumber)
            ->first();

        if (! $sensor || $sensor->device_id !== $device->device_id) {
            throw new AuthorizationException('Sensor is not associated with the authenticated ESP32 board.');
        }

        if ($sensor->status !== 'active') {
            throw new AuthorizationException('Sensor is not active.');
        }

        return $sensor;
    }

    /**
     * Validate a board-level X-Device-Key and verify that the submitted sensor belongs to that board.
     *
     * @return array{device: Esp32Device, device_key: DeviceKey, sensor: Sensor}
     */
    public function authenticateSensorReading(string $plainKey, string $sensorSerialNumber): array
    {
        $auth = $this->authenticateDevice($plainKey);
        $sensor = $this->resolveDeviceSensor($auth['device'], $sensorSerialNumber);

        return [
            'device' => $auth['device'],
            'device_key' => $auth['device_key'],
            'sensor' => $sensor,
        ];
    }
}
