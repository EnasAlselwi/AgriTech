<?php

namespace Tests\Feature;

use App\Mail\EmailVerificationCodeMail;
use App\Mail\PasswordResetCodeMail;
use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class Phase1dAuthLifecycleTest extends TestCase
{
    use RefreshDatabase;

    public function test_forgot_and_reset_password_sends_code_and_revokes_tokens(): void
    {
        Mail::fake();

        $user = User::query()->create([
            'username' => 'farmer_reset',
            'first_name' => 'Ali',
            'last_name' => 'Yemen',
            'email' => 'farmer.reset@example.com',
            'password_hash' => Hash::make('OldPass123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $user->createToken('old-device');

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'FARMER.RESET@example.com',
        ])->assertOk();

        $capturedCode = null;
        Mail::assertSent(PasswordResetCodeMail::class, function (PasswordResetCodeMail $mail) use (&$capturedCode, $user): bool {
            $capturedCode = $mail->code;

            return $mail->hasTo($user->email) && strlen($mail->code) === 6;
        });

        $this->assertNotNull($capturedCode);

        $this->postJson('/api/v1/auth/reset-password', [
            'email' => 'farmer.reset@example.com',
            'code' => $capturedCode,
            'password' => 'NewPass123!',
            'password_confirmation' => 'NewPass123!',
        ])->assertOk();

        $user->refresh();
        $this->assertTrue(Hash::check('NewPass123!', $user->getAuthPassword()));
        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_email_verification_and_change_password_and_logout_all(): void
    {
        Mail::fake();

        $user = User::query()->create([
            'username' => 'farmer_verify',
            'first_name' => 'Saleh',
            'last_name' => 'Haraz',
            'email' => 'saleh@example.com',
            'password_hash' => Hash::make('Initial123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $token1 = $user->createToken('phone-1')->plainTextToken;
        $user->createToken('phone-2');

        $this->withToken($token1)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertOk();

        $code = null;
        Mail::assertSent(EmailVerificationCodeMail::class, function (EmailVerificationCodeMail $mail) use (&$code): bool {
            $code = $mail->code;

            return strlen($mail->code) === 6;
        });

        $this->withToken($token1)
            ->postJson('/api/v1/auth/email/verify', ['code' => $code])
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertNotNull($user->refresh()->email_verified_at);

        $this->withToken($token1)
            ->patchJson('/api/v1/users/me/password', [
                'current_password' => 'Initial123!',
                'password' => 'Updated123!',
                'password_confirmation' => 'Updated123!',
            ])
            ->assertOk();

        $this->assertSame(1, $user->tokens()->count());

        $this->withToken($token1)
            ->postJson('/api/v1/auth/logout-all')
            ->assertOk();

        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_preferences_farmer_location_avatar_and_delete_account(): void
    {
        Storage::fake('public');

        $user = User::query()->create([
            'username' => 'farmer_prefs',
            'first_name' => 'Nasser',
            'last_name' => 'Yafi',
            'email' => 'nasser@example.com',
            'password_hash' => Hash::make('Secret123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        Farmer::query()->create([
            'user_id' => $user->user_id,
            'full_name' => 'Nasser Yafi',
        ]);

        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->patchJson('/api/v1/users/me/preferences', [
                'preferred_language' => 'en',
                'notifications_enabled' => false,
            ])
            ->assertOk()
            ->assertJsonPath('data.preferred_language', 'en')
            ->assertJsonPath('data.notifications_enabled', false);

        $avatar = UploadedFile::fake()->image('avatar.jpg', 400, 400);

        $this->withToken($token)
            ->post('/api/v1/farmers/me', [
                '_method' => 'PATCH',
                'full_name' => 'Nasser Al-Yafi',
                'governorate' => 'لحج',
                'district' => 'يافع',
                'avatar' => $avatar,
            ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('data.governorate', 'لحج')
            ->assertJsonPath('data.district', 'يافع');

        $user->refresh();
        $this->assertNotNull($user->avatar_url);

        $this->withToken($token)
            ->deleteJson('/api/v1/users/me', [
                'password' => 'Secret123!',
            ])
            ->assertOk();

        $this->assertSoftDeleted('users', ['user_id' => $user->user_id]);
        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_register_sends_verification_email_with_signed_link_and_link_verifies_user(): void
    {
        Mail::fake();

        $res = $this->postJson('/api/v1/auth/register', [
            'username' => 'new_signup_farmer',
            'first_name' => 'Salem',
            'last_name' => 'Haraz',
            'email' => 'salem.haraz@example.com',
            'password' => 'StrongPass123!',
            'role' => 'farmer',
        ])
            ->assertCreated()
            ->assertJsonPath('data.verification_email_sent', true);

        $verificationUrl = null;
        Mail::assertSent(EmailVerificationCodeMail::class, function (EmailVerificationCodeMail $mail) use (&$verificationUrl): bool {
            $verificationUrl = $mail->verificationUrl;

            return $mail->hasTo('salem.haraz@example.com')
                && strlen($mail->code) === 6
                && is_string($mail->verificationUrl)
                && str_contains($mail->verificationUrl, 'verify-link');
        });

        $this->assertNotNull($verificationUrl);
        $this->get($verificationUrl)->assertOk();

        $user = User::query()->where('email', 'salem.haraz@example.com')->firstOrFail();
        $this->assertNotNull($user->email_verified_at);
    }

    public function test_email_verification_code_stored_hashed_and_deleted_after_valid_verification(): void
    {
        Mail::fake();

        $user = User::query()->create([
            'username' => 'otp_valid_user',
            'first_name' => 'Amir',
            'last_name' => 'Sanaa',
            'email' => 'amir.valid@example.com',
            'password_hash' => Hash::make('StrongPass123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertOk()
            ->assertJsonPath('data.verification_email_sent', true)
            ->assertJsonPath('data.mail_delivery', 'accepted_by_mailer');

        $code = null;
        Mail::assertSent(EmailVerificationCodeMail::class, function (EmailVerificationCodeMail $mail) use (&$code): bool {
            $code = $mail->code;

            return strlen($mail->code) === 6;
        });

        $record = DB::table('email_verification_codes')
            ->where('email', 'amir.valid@example.com')
            ->first();
        $this->assertNotNull($record);
        $this->assertNotSame($code, $record->code_hash);
        $this->assertTrue(Hash::check((string) $code, (string) $record->code_hash));

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verify', ['code' => $code])
            ->assertOk()
            ->assertJsonPath('success', true);

        $this->assertNotNull($user->refresh()->email_verified_at);
        $this->assertDatabaseMissing('email_verification_codes', [
            'email' => 'amir.valid@example.com',
        ]);
    }

    public function test_email_verification_rejects_invalid_and_expired_codes(): void
    {
        Mail::fake();

        $user = User::query()->create([
            'username' => 'otp_invalid_user',
            'first_name' => 'Tariq',
            'last_name' => 'Ibb',
            'email' => 'tariq.otp@example.com',
            'password_hash' => Hash::make('StrongPass123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertOk();

        $code = null;
        Mail::assertSent(EmailVerificationCodeMail::class, function (EmailVerificationCodeMail $mail) use (&$code): bool {
            $code = $mail->code;

            return true;
        });

        $wrongCode = $code === '000000' ? '111111' : '000000';
        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verify', ['code' => $wrongCode])
            ->assertStatus(422)
            ->assertJsonPath('success', false)
            ->assertJsonPath('message', 'Invalid verification code.');
        $this->assertNull($user->refresh()->email_verified_at);

        DB::table('email_verification_codes')
            ->where('email', 'tariq.otp@example.com')
            ->update(['expires_at' => now()->subMinute()]);

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verify', ['code' => $code])
            ->assertStatus(422)
            ->assertJsonPath('success', false)
            ->assertJsonPath('message', 'Verification code has expired.');
        $this->assertNull($user->refresh()->email_verified_at);
        $this->assertDatabaseMissing('email_verification_codes', [
            'email' => 'tariq.otp@example.com',
        ]);
    }

    public function test_resend_replaces_previous_verification_code(): void
    {
        Mail::fake();

        $user = User::query()->create([
            'username' => 'otp_resend_user',
            'first_name' => 'Fares',
            'last_name' => 'Taiz',
            'email' => 'fares.resend@example.com',
            'password_hash' => Hash::make('StrongPass123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        $sentCodes = [];
        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertOk();
        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertOk();

        Mail::assertSent(EmailVerificationCodeMail::class, function (EmailVerificationCodeMail $mail) use (&$sentCodes): bool {
            $sentCodes[] = $mail->code;

            return true;
        });

        $this->assertCount(2, $sentCodes);
        [$firstCode, $secondCode] = $sentCodes;

        if ($firstCode !== $secondCode) {
            $this->withToken($token)
                ->postJson('/api/v1/auth/email/verify', ['code' => $firstCode])
                ->assertStatus(422)
                ->assertJsonPath('message', 'Invalid verification code.');
        }

        $this->assertSame(
            1,
            DB::table('email_verification_codes')->where('email', 'fares.resend@example.com')->count()
        );

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verify', ['code' => $secondCode])
            ->assertOk()
            ->assertJsonPath('success', true);
        $this->assertNotNull($user->refresh()->email_verified_at);
    }

    public function test_log_mailer_reports_logged_locally_status(): void
    {
        config(['mail.default' => 'log']);
        Mail::fake();

        $this->postJson('/api/v1/auth/register', [
            'username' => 'log_mailer_farmer',
            'first_name' => 'Hani',
            'last_name' => 'Haraz',
            'email' => 'hani.log@example.com',
            'password' => 'StrongPass123!',
            'role' => 'farmer',
        ])
            ->assertCreated()
            ->assertJsonPath('data.verification_email_sent', true)
            ->assertJsonPath('data.mail_delivery', 'logged_locally')
            ->assertJsonPath(
                'message',
                'Verification code was generated and written to the server log only (MAIL_MAILER=log); SMTP is not configured for inbox delivery.'
            );
    }

    public function test_mail_transport_failure_on_resend_returns_502(): void
    {
        $user = User::query()->create([
            'username' => 'smtp_fail_user',
            'first_name' => 'Omar',
            'last_name' => 'Aden',
            'email' => 'omar.fail@example.com',
            'password_hash' => Hash::make('StrongPass123!'),
            'role' => 'farmer',
            'account_status' => 'active',
        ]);
        $token = $user->createToken('mobile')->plainTextToken;

        Mail::shouldReceive('to')
            ->once()
            ->with('omar.fail@example.com')
            ->andThrow(new \RuntimeException('SMTP connection refused'));

        $this->withToken($token)
            ->postJson('/api/v1/auth/email/verification-notification')
            ->assertStatus(502)
            ->assertJsonPath('success', false)
            ->assertJsonPath('data.verification_email_sent', false)
            ->assertJsonPath('data.mail_delivery', 'failed');
    }
}
