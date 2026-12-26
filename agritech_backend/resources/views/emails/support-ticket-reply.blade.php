<!doctype html>
<html lang="{{ $isArabic ? 'ar' : 'en' }}" dir="{{ $isArabic ? 'rtl' : 'ltr' }}">
<body style="font-family: Arial, sans-serif; color: #1b2a1e; line-height: 1.6;">
    @if ($isArabic)
        <h2 style="color: #2c6222;">رد جديد من فريق دعم AgriTech</h2>
        <p>رقم التذكرة: <strong>{{ $ticketNumber }}</strong></p>
        <p>الحالة الحالية: <strong>{{ $ticketStatus }}</strong></p>
        <div style="background: #f3f7f2; padding: 14px; border-radius: 8px; margin: 12px 0;">
            {{ $replyMessage }}
        </div>
        <p>يمكنك متابعة المحادثة والرد من داخل تطبيق AgriTech عبر قسم تذاكر الدعم.</p>
    @else
        <h2 style="color: #2c6222;">New Reply from AgriTech Support</h2>
        <p>Ticket Number: <strong>{{ $ticketNumber }}</strong></p>
        <p>Current Status: <strong>{{ $ticketStatus }}</strong></p>
        <div style="background: #f3f7f2; padding: 14px; border-radius: 8px; margin: 12px 0;">
            {{ $replyMessage }}
        </div>
        <p>You can continue the conversation inside the AgriTech app under My Support Tickets.</p>
    @endif
</body>
</html>
