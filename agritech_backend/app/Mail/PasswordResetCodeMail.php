<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class PasswordResetCodeMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly string $code,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: 'AgriTech - رمز إعادة تعيين كلمة المرور / Password Reset Code',
        );
    }

    public function content(): Content
    {
        return new Content(
            htmlString: $this->buildHtml(),
        );
    }

    private function buildHtml(): string
    {
        $name = e(trim($this->user->first_name.' '.$this->user->last_name) ?: $this->user->username);
        $code = e($this->code);

        return <<<HTML
        <div dir="rtl" style="font-family: Arial, sans-serif; line-height: 1.7; color: #1f2937; max-width: 520px; margin: auto; padding: 24px; border: 1px solid #e5e7eb; border-radius: 12px;">
          <h2 style="color: #1b5e20; margin-top: 0;">AgriTech - إعادة تعيين كلمة المرور</h2>
          <p>مرحباً <strong>{$name}</strong>،</p>
          <p>استخدم الرمز التالي لإعادة تعيين كلمة المرور الخاصة بحسابك (صالح لمدة 15 دقيقة):</p>
          <div style="font-size: 28px; font-weight: bold; letter-spacing: 6px; text-align: center; padding: 16px; background: #f3f4f6; border-radius: 8px; color: #1b5e20; margin: 16px 0;">
            {$code}
          </div>
          <p style="font-size: 13px; color: #6b7280;">إذا لم تطلب إعادة تعيين كلمة المرور، يمكنك تجاهل هذه الرسالة.</p>
        </div>
        HTML;
    }
}
