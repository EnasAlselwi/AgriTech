<?php

namespace Tests\Feature;

use App\Mail\EmailVerificationCodeMail;
use App\Mail\PasswordResetCodeMail;
use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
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
}
