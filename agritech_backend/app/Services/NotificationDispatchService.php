<?php

namespace App\Services;

use App\Jobs\SendFcmNotificationJob;
use App\Models\DiseaseCaseLog;
use App\Models\Farm;
use App\Models\Notification;
use App\Models\Sensor;
use App\Models\SensorReading;
use Carbon\CarbonInterface;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Log;
use Throwable;

class NotificationDispatchService
{
    public const DEFAULT_SENSOR_COOLDOWN_MINUTES = 30;

    public function notifyUser(
        int $userId,
        string $title,
        string $message,
        string $notificationType,
        ?int $referenceId = null,
        ?int $reservationOrderId = null,
        ?CarbonInterface $timestamp = null,
    ): ?Notification {
        try {
            $notification = Notification::query()->create([
                'user_id' => $userId,
                'reservation_order_id' => $reservationOrderId,
                'title' => $title,
                'message' => $message,
                'notification_type' => $notificationType,
                'read_status' => 'unread',
                'notification_timestamp' => ($timestamp ?? Carbon::now())->toDateTimeString(),
                'reference_id' => $referenceId,
            ]);
        } catch (Throwable $e) {
            Log::warning('Failed to persist notification record.', [
                'user_id' => $userId,
                'notification_type' => $notificationType,
                'reference_id' => $referenceId,
                'error' => $e->getMessage(),
            ]);

            return null;
        }

        $this->dispatchExistingNotification($notification);

        return $notification;
    }

    public function dispatchExistingNotification(Notification $notification): void
    {
        try {
            SendFcmNotificationJob::dispatch($notification->notification_id)->afterCommit();
        } catch (Throwable $e) {
            Log::warning('Failed to dispatch FCM notification job.', [
                'notification_id' => $notification->notification_id,
                'user_id' => $notification->user_id,
                'error' => $e->getMessage(),
            ]);
        }
    }

    public function notifySensorAlertIfAllowed(
        Sensor $sensor,
        SensorReading $reading,
        array $triggeredRuleNames,
    ): ?Notification {
        if ($triggeredRuleNames === []) {
            return null;
        }

        try {
            $sensor->loadMissing(['field.farm.farmer', 'device.farmer']);
            $farmerUserId = $sensor->field?->farm?->farmer?->user_id
                ?? $sensor->device?->farmer?->user_id;

            if ($farmerUserId === null) {
                return null;
            }

            $cooldownMinutes = max(
                1,
                (int) config('firebase.sensor_alert_cooldown_minutes', self::DEFAULT_SENSOR_COOLDOWN_MINUTES),
            );
            $cooldownCutoff = Carbon::now()->subMinutes($cooldownMinutes)->toDateTimeString();

            $inCooldown = Notification::query()
                ->where('user_id', $farmerUserId)
                ->where('notification_type', 'sensor_alert')
                ->where('reference_id', $sensor->sensor_id)
                ->where('notification_timestamp', '>=', $cooldownCutoff)
                ->exists();

            if ($inCooldown) {
                return null;
            }

            $farmName = $sensor->field?->farm?->farm_name;
            $rulesText = implode('، ', array_values(array_unique($triggeredRuleNames)));
            $readingsSummary = $this->formatSensorMetrics($reading);
            $locationPrefix = $farmName ? "في مزرعة {$farmName} " : '';

            $title = "تنبيه قراءة الحساس ({$sensor->sensor_type})";
            $message = "تم رصد تجاوز حد التنبيه {$locationPrefix}للحساس {$sensor->serial_number} ({$rulesText}){$readingsSummary}.";

            return $this->notifyUser(
                userId: (int) $farmerUserId,
                title: $title,
                message: $message,
                notificationType: 'sensor_alert',
                referenceId: (int) $sensor->sensor_id,
            );
        } catch (Throwable $e) {
            Log::warning('Failed to prepare sensor alert notification.', [
                'sensor_id' => $sensor->sensor_id,
                'reading_id' => $reading->reading_id,
                'error' => $e->getMessage(),
            ]);

            return null;
        }
    }

    public function notifyDiagnosisCompleted(DiseaseCaseLog $caseLog, ?Farm $farm = null): ?Notification
    {
        try {
            $caseLog->loadMissing(['farm.farmer', 'disease']);
            $resolvedFarm = $farm ?? $caseLog->farm;
            $resolvedFarm?->loadMissing('farmer');

            $farmerUserId = $resolvedFarm?->farmer?->user_id;
            if ($farmerUserId === null) {
                return null;
            }

            $diseaseLabel = $caseLog->disease?->name_ar
                ?? $caseLog->disease?->name_en
                ?? ($caseLog->predicted_label ?: 'نتيجة فحص');

            $confidencePercent = round(((float) $caseLog->confidence_score) * 100, 1);
            $farmName = $resolvedFarm?->farm_name;
            $farmSuffix = $farmName ? " لمزرعة {$farmName}" : '';

            $title = 'اكتمال تحليل المرض بالذكاء الاصطناعي';
            $message = "تم حفظ نتيجة التحليل{$farmSuffix}: {$diseaseLabel} (نسبة الثقة {$confidencePercent}%).";

            return $this->notifyUser(
                userId: (int) $farmerUserId,
                title: $title,
                message: $message,
                notificationType: 'disease_alert',
                referenceId: (int) $caseLog->case_id,
            );
        } catch (Throwable $e) {
            Log::warning('Failed to prepare diagnosis notification.', [
                'case_id' => $caseLog->case_id,
                'error' => $e->getMessage(),
            ]);

            return null;
        }
    }

    private function formatSensorMetrics(SensorReading $reading): string
    {
        $parts = [];

        if ($reading->temperature !== null) {
            $parts[] = "الحرارة: {$reading->temperature}°C";
        }
        if ($reading->air_humidity !== null) {
            $parts[] = "رطوبة الهواء: {$reading->air_humidity}%";
        }
        if ($reading->soil_humidity !== null) {
            $parts[] = "رطوبة التربة: {$reading->soil_humidity}%";
        }

        return $parts !== [] ? ' — '.implode(' | ', $parts) : '';
    }
}
