<?php

namespace Tests\Fakes;

use App\Contracts\Firebase\FirebaseRealtimeDatabaseInterface;

class FakeFirebaseRealtimeDatabase implements FirebaseRealtimeDatabaseInterface
{
    /** @var array<string, array<string, mixed>> */
    public array $state = [];

    public function syncLatestSensorReading(int $deviceId, int $sensorId, array $readingPayload): bool
    {
        $this->state["devices/{$deviceId}/sensors/{$sensorId}/latest"] = $readingPayload;

        return true;
    }

    public function updateDeviceOnlineStatus(int $deviceId, bool $online, string $lastSeenIso): bool
    {
        $this->state["devices/{$deviceId}/status"] = [
            'online' => $online,
            'last_seen_at' => $lastSeenIso,
        ];

        return true;
    }
}
