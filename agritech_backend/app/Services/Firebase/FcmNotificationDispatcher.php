<?php

namespace App\Services\Firebase;

use App\Contracts\Firebase\FirebaseMessagingInterface;
use App\Models\Notification;
use App\Models\UserDeviceToken;
use Illuminate\Support\Facades\Log;

class FcmNotificationDispatcher
{
    public function __construct(
        private readonly FirebaseMessagingInterface $messaging,
    ) {}

    /**
     * Dispatch a persisted SQLite Notification to all active FCM device tokens for its recipient.
     * Permanently deletes tokens reported permanently invalid by FCM (Approved v6 Q5).
     *
     * @return array{sent: int, failed: int, deleted_invalid: int}
     */
    public function dispatch(Notification $notification): array
    {
        $tokens = UserDeviceToken::query()
            ->where('user_id', $notification->user_id)
            ->where('is_active', true)
            ->get();

        $sent = 0;
        $failed = 0;
        $deletedInvalid = 0;

        $payloadData = array_filter([
            'notification_id' => (string) $notification->notification_id,
            'notification_type' => (string) $notification->notification_type,
            'reservation_order_id' => $notification->reservation_order_id !== null ? (string) $notification->reservation_order_id : null,
            'reference_id' => $notification->reference_id !== null ? (string) $notification->reference_id : null,
        ], fn ($v) => $v !== null);

        foreach ($tokens as $token) {
            $result = $this->messaging->sendToToken(
                $token->fcm_token,
                $token->platform,
                $notification->title,
                $notification->message,
                $payloadData,
            );

            if ($result['ok']) {
                $sent++;
                $token->last_used_at = now();
                $token->save();

                continue;
            }

            if ($result['permanent_invalid']) {
                Log::info('Deleting permanently invalid FCM device token.', [
                    'device_token_id' => $token->device_token_id,
                    'user_id' => $token->user_id,
                    'platform' => $token->platform,
                    'error' => $result['error'],
                ]);
                $token->delete();
                $deletedInvalid++;

                continue;
            }

            $failed++;
        }

        return [
            'sent' => $sent,
            'failed' => $failed,
            'deleted_invalid' => $deletedInvalid,
        ];
    }
}
