<?php

namespace Tests\Fakes;

use App\Contracts\Firebase\FirebaseMessagingInterface;

class FakeFirebaseMessaging implements FirebaseMessagingInterface
{
    /** @var array<int, array<string, mixed>> */
    public array $sent = [];

    /** @var array<int, string> */
    public array $permanentlyInvalidTokens = [];

    /** @var array<int, string> */
    public array $transientFailTokens = [];

    public function sendToToken(
        string $fcmToken,
        string $platform,
        string $title,
        string $body,
        array $data = [],
    ): array {
        if (in_array($fcmToken, $this->permanentlyInvalidTokens, true)) {
            return [
                'ok' => false,
                'permanent_invalid' => true,
                'message_id' => null,
                'error' => 'UNREGISTERED',
            ];
        }

        if (in_array($fcmToken, $this->transientFailTokens, true)) {
            return [
                'ok' => false,
                'permanent_invalid' => false,
                'message_id' => null,
                'error' => 'UNAVAILABLE',
            ];
        }

        $this->sent[] = [
            'token' => $fcmToken,
            'platform' => $platform,
            'title' => $title,
            'body' => $body,
            'data' => $data,
        ];

        return [
            'ok' => true,
            'permanent_invalid' => false,
            'message_id' => 'projects/fake/messages/'.count($this->sent),
            'error' => null,
        ];
    }
}
