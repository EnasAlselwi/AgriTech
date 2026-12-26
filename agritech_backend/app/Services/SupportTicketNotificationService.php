<?php

namespace App\Services;

use App\Mail\SupportTicketReplyMail;
use App\Models\Notification;
use App\Models\SupportReply;
use App\Models\SupportTicket;
use App\Models\User;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

class SupportTicketNotificationService
{
    public function __construct(
        private readonly NotificationDispatchService $notifications,
    ) {}

    /**
     * Notify authorized active support staff (admin role) of a newly created ticket.
     * Privacy rule: never include ticket description or private contact data in previews.
     */
    public function notifyStaffNewTicket(SupportTicket $ticket): int
    {
        $ticketNo = $ticket->ticket_number ?: ('#'.$ticket->ticket_id);
        $admins = User::query()
            ->where('role', 'admin')
            ->where('account_status', 'active')
            ->where('notifications_enabled', true)
            ->get();

        $sentCount = 0;
        foreach ($admins as $admin) {
            if ((int) $admin->user_id === (int) $ticket->user_id) {
                continue;
            }
            $isAr = ($admin->preferred_language ?? 'ar') !== 'en';
            $title = $isAr
                ? "تذكرة دعم جديدة ({$ticketNo})"
                : "New Support Ticket ({$ticketNo})";
            $message = $isAr
                ? 'تم استلام طلب دعم جديد. افتح لوحة الدعم لمراجعة التفاصيل.'
                : 'A new support ticket has been submitted. Open Support Management to review it.';

            if ($this->createIfNotDuplicate((int) $admin->user_id, $title, $message, (int) $ticket->ticket_id)) {
                $sentCount++;
            }
        }

        return $sentCount;
    }

    /**
     * Notify the ticket owner when an Admin replies (optionally requesting more info).
     * Never exposes the reply body or ticket description in the notification preview.
     */
    public function notifyOwnerAdminReply(SupportTicket $ticket, bool $requestingInfo = false): bool
    {
        $owner = User::query()->find($ticket->user_id);
        if (! $owner || ! $owner->notifications_enabled) {
            return false;
        }

        $ticketNo = $ticket->ticket_number ?: ('#'.$ticket->ticket_id);
        $isAr = ($owner->preferred_language ?? 'ar') !== 'en';

        if ($requestingInfo || $ticket->ticket_status === 'waiting_for_farmer') {
            $title = $isAr
                ? "مطلوب معلومات إضافية ({$ticketNo})"
                : "Additional Information Requested ({$ticketNo})";
            $message = $isAr
                ? 'طلب فريق الدعم معلومات إضافية حول تذكرتك. يرجى فتح التذكرة للرد.'
                : 'Support requested additional information on your ticket. Open the ticket to reply.';
        } else {
            $title = $isAr
                ? "رد جديد من فريق الدعم ({$ticketNo})"
                : "New Reply from Support ({$ticketNo})";
            $message = $isAr
                ? 'أضاف فريق الدعم رداً على تذكرتك. افتح التذكرة لعرض المحادثة.'
                : 'Support added a reply to your ticket. Open the ticket to view the conversation.';
        }

        return $this->createIfNotDuplicate((int) $owner->user_id, $title, $message, (int) $ticket->ticket_id);
    }

    /**
     * Notify the ticket owner when ticket status changes.
     */
    public function notifyOwnerStatusChanged(SupportTicket $ticket, string $newStatus): bool
    {
        $owner = User::query()->find($ticket->user_id);
        if (! $owner || ! $owner->notifications_enabled) {
            return false;
        }

        $ticketNo = $ticket->ticket_number ?: ('#'.$ticket->ticket_id);
        $isAr = ($owner->preferred_language ?? 'ar') !== 'en';
        $statusLabel = $this->statusLabel($newStatus, $isAr);

        if ($newStatus === 'waiting_for_farmer') {
            $title = $isAr
                ? "مطلوب معلومات إضافية ({$ticketNo})"
                : "Additional Information Requested ({$ticketNo})";
            $message = $isAr
                ? 'تذكرتك الآن بانتظار ردك. يرجى فتح التذكرة وإرسال التفاصيل المطلوبة.'
                : 'Your ticket is waiting for your reply. Open the ticket to respond.';
        } else {
            $title = $isAr
                ? "تحديث حالة التذكرة ({$ticketNo})"
                : "Ticket Status Updated ({$ticketNo})";
            $message = $isAr
                ? "تم تحديث حالة تذكرتك إلى: {$statusLabel}."
                : "Your ticket status was updated to: {$statusLabel}.";
        }

        return $this->createIfNotDuplicate((int) $owner->user_id, $title, $message, (int) $ticket->ticket_id);
    }

    /**
     * Notify the assigned admin when a ticket owner adds a follow-up reply.
     */
    public function notifyStaffOwnerReply(SupportTicket $ticket): int
    {
        $ticketNo = $ticket->ticket_number ?: ('#'.$ticket->ticket_id);
        $recipients = $ticket->assigned_to
            ? User::query()
                ->where('user_id', $ticket->assigned_to)
                ->where('role', 'admin')
                ->where('account_status', 'active')
                ->where('notifications_enabled', true)
                ->get()
            : User::query()
                ->where('role', 'admin')
                ->where('account_status', 'active')
                ->where('notifications_enabled', true)
                ->get();

        $sentCount = 0;
        foreach ($recipients as $admin) {
            if ((int) $admin->user_id === (int) $ticket->user_id) {
                continue;
            }
            $isAr = ($admin->preferred_language ?? 'ar') !== 'en';
            $title = $isAr
                ? "رد جديد من المزارع ({$ticketNo})"
                : "New Farmer Reply ({$ticketNo})";
            $message = $isAr
                ? 'أضاف صاحب التذكرة رداً جديداً. افتح لوحة الدعم للمتابعة.'
                : 'The ticket owner posted a new reply. Open Support Management to respond.';

            if ($this->createIfNotDuplicate((int) $admin->user_id, $title, $message, (int) $ticket->ticket_id)) {
                $sentCount++;
            }
        }

        return $sentCount;
    }

    /**
     * Honestly attempt email notification when an Admin replies to an email-preferred ticket.
     * Never claims an email was sent when MAIL_MAILER is log/array or unconfigured.
     *
     * @return 'not_applicable'|'not_configured'|'queued'|'sent'|'failed'
     */
    public function sendAdminReplyEmailIfPreferred(SupportTicket $ticket, SupportReply $reply): string
    {
        if ($ticket->preferred_contact !== 'email') {
            return 'not_applicable';
        }

        $owner = User::query()->find($ticket->user_id);
        if (! $owner || trim((string) $owner->email) === '') {
            return 'failed';
        }

        $defaultMailer = (string) config('mail.default', 'log');
        if (in_array($defaultMailer, ['log', 'array', 'null', ''], true)) {
            return 'not_configured';
        }

        if ($defaultMailer === 'smtp') {
            $host = trim((string) config('mail.mailers.smtp.host', ''));
            $port = (int) config('mail.mailers.smtp.port', 0);
            if ($host === '' || $port <= 0) {
                return 'not_configured';
            }
        }

        try {
            $mailable = new SupportTicketReplyMail(
                ticket: $ticket,
                reply: $reply,
                recipientLocale: ($owner->preferred_language ?? 'ar') === 'en' ? 'en' : 'ar',
            );
            Mail::to($owner->email)->send($mailable);

            return 'sent';
        } catch (Throwable $e) {
            Log::warning('Support ticket reply email delivery failed.', [
                'ticket_id' => $ticket->ticket_id,
                'reply_id' => $reply->id,
                'mailer' => $defaultMailer,
                'error' => $e->getMessage(),
            ]);

            return 'failed';
        }
    }

    private function createIfNotDuplicate(
        int $userId,
        string $title,
        string $message,
        int $ticketId,
    ): bool {
        $duplicateExists = Notification::query()
            ->where('user_id', $userId)
            ->where('notification_type', 'inquiry')
            ->where('reference_id', $ticketId)
            ->where('title', $title)
            ->where('message', $message)
            ->where('notification_timestamp', '>=', now()->subSeconds(10)->toDateTimeString())
            ->exists();

        if ($duplicateExists) {
            return false;
        }

        $created = $this->notifications->notifyUser(
            userId: $userId,
            title: $title,
            message: $message,
            notificationType: 'inquiry',
            referenceId: $ticketId,
        );

        return $created !== null;
    }

    private function statusLabel(string $status, bool $isAr): string
    {
        return match ($status) {
            'open' => $isAr ? 'جديدة' : 'New',
            'under_review' => $isAr ? 'قيد المراجعة' : 'Under Review',
            'in_progress' => $isAr ? 'قيد المعالجة' : 'In Progress',
            'waiting_for_farmer' => $isAr ? 'بانتظار رد المزارع' : 'Waiting for Farmer',
            'resolved' => $isAr ? 'تم الحل' : 'Resolved',
            'closed' => $isAr ? 'مغلقة' : 'Closed',
            default => $status,
        };
    }
}
