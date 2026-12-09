<?php

namespace App\Contracts\Firebase;

interface FirebaseRealtimeDatabaseInterface
{
    /**
     * Publish only the latest live sensor reading to RTDB. SQLite remains the sole source of truth for history.
     *
     * @param  array<string, mixed>  $readingPayload
     */
    public function syncLatestSensorReading(int $deviceId, int $sensorId, array $readingPayload): bool;

    /**
     * Publish live ESP32 online/offline presence state to RTDB.
     */
    public function updateDeviceOnlineStatus(int $deviceId, bool $online, string $lastSeenIso): bool;
}
