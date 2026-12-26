<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class EmailVerificationCodeMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly string $code,
        public readonly ?string $verificationUrl = null,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: 'AgriTech - تأكيد البريد الإلكتروني / Verify Your Email',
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
        $buttonBlock = '';

        if ($this->verificationUrl !== null && $this->verificationUrl !== '') {
            $url = e($this->verificationUrl);
            $buttonBlock = <<<HTML
            <div style="text-align: center; margin: 20px 0;">
              <a href="{$url}" style="display: inline-block; padding: 12px 28px; background: #1b5e20; color: #ffffff; text-decoration: none; font-weight: bold; border-radius: 8px; font-size: 15px;">
                تأكيد البريد الإلكتروني الآن
              </a>
            </div>
            <p style="font-size: 13px; color: #4b5563; text-align: center;">أو أدخل الرمز التالي داخل التطبيق:</p>
            HTML;
        }

        return <<<HTML
        <div dir="rtl" style="font-family: Arial, sans-serif; line-height: 1.7; color: #1f2937; max-width: 520px; margin: auto; padding: 24px; border: 1px solid #e5e7eb; border-radius: 12px;">
          <h2 style="color: #1b5e20; margin-top: 0;">AgriTech - تأكيد البريد الإلكتروني</h2>
          <p>مرحباً <strong>{$name}</strong>،</p>
          <p>شكراً لتسجيلك في منصة AgriTech! يرجى تأكيد بريدك الإلكتروني (صالح لمدة 15 دقيقة):</p>
          {$buttonBlock}
          <div style="font-size: 28px; font-weight: bold; letter-spacing: 6px; text-align: center; padding: 16px; background: #f3f4f6; border-radius: 8px; color: #1b5e20; margin: 16px 0;">
            {$code}
          </div>
          <p style="font-size: 13px; color: #6b7280;">إذا لم تقم بإنشاء هذا الحساب، يمكنك تجاهل هذه الرسالة.</p>
        </div>
        HTML;
    }
}
