<?php

namespace App\Mail;

use App\Models\SupportReply;
use App\Models\SupportTicket;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class SupportTicketReplyMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly SupportTicket $ticket,
        public readonly SupportReply $reply,
        public readonly string $recipientLocale = 'ar',
    ) {}

    public function envelope(): Envelope
    {
        $ticketNo = $this->ticket->ticket_number ?: ('#'.$this->ticket->ticket_id);
        $subject = $this->recipientLocale === 'en'
            ? "AgriTech Support Update — {$ticketNo}"
            : "تحديث تذكرة الدعم في AgriTech — {$ticketNo}";

        return new Envelope(subject: $subject);
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.support-ticket-reply',
            with: [
                'ticketNumber' => $this->ticket->ticket_number ?: ('#'.$this->ticket->ticket_id),
                'ticketStatus' => $this->ticket->ticket_status,
                'replyMessage' => $this->reply->message,
                'isArabic' => $this->recipientLocale !== 'en',
            ],
        );
    }
}
