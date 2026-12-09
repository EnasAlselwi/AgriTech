<?php

namespace App\Services\Firebase;

use App\Contracts\Firebase\FirebaseRealtimeDatabaseInterface;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class HttpFirebaseRealtimeDatabaseService implements FirebaseRealtimeDatabaseInterface
{
    private const SCOPES = [
        'https://www.googleapis.com/auth/userinfo.email',
        'https://www.googleapis.com/auth/firebase.database',
    ];

    public function __construct(
        private readonly FirebaseAccessTokenProvider $tokens,
    ) {}

    public function syncLatestSensorReading(int $deviceId, int $sensorId, array $readingPayload): bool
    {
        $baseUrl = $this->requireDatabaseUrl();
        $accessToken = $this->tokens->getAccessToken(self::SCOPES);
        $url = "{$baseUrl}/devices/{$deviceId}/sensors/{$sensorId}/latest.json";

        return $this->putJson($url, $accessToken, $readingPayload, [
            'device_id' => $deviceId,
            'sensor_id' => $sensorId,
        ]);
    }

    public function updateDeviceOnlineStatus(int $deviceId, bool $online, string $lastSeenIso): bool
    {
        $baseUrl = $this->requireDatabaseUrl();
        $accessToken = $this->tokens->getAccessToken(self::SCOPES);
        $url = "{$baseUrl}/devices/{$deviceId}/status.json";

        return $this->putJson($url, $accessToken, [
            'online' => $online,
            'last_seen_at' => $lastSeenIso,
        ], [
            'device_id' => $deviceId,
        ]);
    }

    private function putJson(string $url, string $accessToken, array $payload, array $context): bool
    {
        try {
            $response = Http::withToken($accessToken)
                ->timeout((int) config('firebase.http.timeout_seconds', 10))
                ->retry(
                    (int) config('firebase.http.retry_times', 3),
                    (int) config('firebase.http.retry_sleep_ms', 200),
                )
                ->put($url, $payload);

            if ($response->successful()) {
                return true;
            }

            Log::warning('Firebase RTDB sync returned non-success status.', [
                ...$context,
                'status' => $response->status(),
            ]);

            return false;
        } catch (Throwable $e) {
            Log::error('Firebase RTDB sync failed.', [
                ...$context,
                'error' => $e->getMessage(),
            ]);

            return false;
        }
    }

    private function requireDatabaseUrl(): string
    {
        $url = rtrim((string) config('firebase.database_url', ''), '/');
        if ($url === '') {
            throw new FirebaseNotConfiguredException('FIREBASE_DATABASE_URL is not configured.');
        }

        return $url;
    }
}
