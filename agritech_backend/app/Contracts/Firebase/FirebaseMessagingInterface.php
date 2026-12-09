<?php

namespace App\Contracts\Firebase;

interface FirebaseMessagingInterface
{
    /**
     * Send an FCM push notification to a single registered device token.
     *
     * @param  array<string, string>  $data
     * @return array{ok: bool, permanent_invalid: bool, message_id: ?string, error: ?string}
     */
    public function sendToToken(
        string $fcmToken,
        string $platform,
        string $title,
        string $body,
        array $data = [],
    ): array;
}
