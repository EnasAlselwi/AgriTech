<?php

namespace App\Jobs;

use App\Models\Notification;
use App\Services\Firebase\FcmNotificationDispatcher;
use App\Services\Firebase\FirebaseNotConfiguredException;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;

class SendFcmNotificationJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    /** @var array<int, int> */
    public array $backoff = [10, 60, 300];

    public function __construct(
        public readonly int $notificationId,
    ) {}

    public function handle(FcmNotificationDispatcher $dispatcher): void
    {
        $notification = Notification::query()->find($this->notificationId);

        if (! $notification) {
            return;
        }

        try {
            $result = $dispatcher->dispatch($notification);
            if (($result['failed'] ?? 0) > 0 && ($result['sent'] ?? 0) === 0) {
                throw new \RuntimeException('All FCM deliveries failed for notification '.$this->notificationId);
            }
        } catch (FirebaseNotConfiguredException $e) {
            Log::warning('Skipping FCM push delivery because Firebase is not configured.', [
                'notification_id' => $this->notificationId,
                'error' => $e->getMessage(),
            ]);
        }
    }
}
