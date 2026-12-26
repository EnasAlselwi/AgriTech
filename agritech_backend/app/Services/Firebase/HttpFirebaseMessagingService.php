<?php

namespace App\Services\Firebase;

use App\Contracts\Firebase\FirebaseMessagingInterface;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class HttpFirebaseMessagingService implements FirebaseMessagingInterface
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    public function __construct(
        private readonly FirebaseAccessTokenProvider $tokens,
    ) {}

    public function sendToToken(
        string $fcmToken,
        string $platform,
        string $title,
        string $body,
        array $data = [],
    ): array {
        $projectId = (string) config('firebase.project_id', '');
        if ($projectId === '') {
            throw new FirebaseNotConfiguredException('FIREBASE_PROJECT_ID is not configured.');
        }

        $accessToken = $this->tokens->getAccessToken([self::SCOPE]);
        $url = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";

        $message = [
            'token' => $fcmToken,
            'notification' => [
                'title' => $title,
                'body' => $body,
            ],
            'data' => array_map('strval', $data),
        ];

        if ($platform === 'android') {
            $message['android'] = [
                'priority' => 'high',
                'notification' => [
                    'channel_id' => 'agritech_notifications',
                ],
            ];
        } elseif ($platform === 'web') {
            $message['webpush'] = ['headers' => ['Urgency' => 'high']];
        } elseif ($platform === 'ios') {
            $message['apns'] = ['headers' => ['apns-priority' => '10']];
        }

        try {
            $response = Http::withToken($accessToken)
                ->timeout((int) config('firebase.http.timeout_seconds', 10))
                ->retry(
                    (int) config('firebase.http.retry_times', 3),
                    (int) config('firebase.http.retry_sleep_ms', 200),
                    fn ($exception): bool => $exception instanceof \Illuminate\Http\Client\ConnectionException,
                    throw: false,
                )
                ->post($url, ['message' => $message]);

            if ($response->successful()) {
                return [
                    'ok' => true,
                    'permanent_invalid' => false,
                    'message_id' => $response->json('name'),
                    'error' => null,
                ];
            }

            $errorStatus = (string) ($response->json('error.status') ?? '');
            $errorCode = (string) ($response->json('error.details.0.errorCode') ?? '');
            $permanentInvalid = in_array($errorCode, ['UNREGISTERED', 'INVALID_ARGUMENT'], true)
                || in_array($errorStatus, ['NOT_FOUND', 'INVALID_ARGUMENT'], true);

            Log::warning('FCM delivery failed for device token.', [
                'platform' => $platform,
                'http_status' => $response->status(),
                'error_status' => $errorStatus,
                'error_code' => $errorCode,
                'permanent_invalid' => $permanentInvalid,
            ]);

            return [
                'ok' => false,
                'permanent_invalid' => $permanentInvalid,
                'message_id' => null,
                'error' => $errorCode !== '' ? $errorCode : "HTTP {$response->status()}",
            ];
        } catch (Throwable $e) {
            Log::error('FCM delivery exception.', [
                'platform' => $platform,
                'error' => $e->getMessage(),
            ]);

            return [
                'ok' => false,
                'permanent_invalid' => false,
                'message_id' => null,
                'error' => $e->getMessage(),
            ];
        }
    }
}
