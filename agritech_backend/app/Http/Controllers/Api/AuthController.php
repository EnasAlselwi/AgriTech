<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\ChangePasswordRequest;
use App\Http\Requests\Auth\ForgotPasswordRequest;
use App\Http\Requests\Auth\GoogleAuthRequest;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Requests\Auth\ResetPasswordRequest;
use App\Http\Requests\Auth\SocialAuthRequest;
use App\Http\Requests\Auth\UpdateUserPreferencesRequest;
use App\Http\Requests\Auth\UpdateUserProfileRequest;
use App\Mail\EmailVerificationCodeMail;
use App\Mail\PasswordResetCodeMail;
use App\Models\Buyer;
use App\Models\Farmer;
use App\Models\User;
use App\Services\AvatarImageService;
use App\Services\Firebase\FirebaseNotConfiguredException;
use App\Services\Firebase\InvalidFirebaseIdTokenException;
use App\Services\SocialAuthService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\URL;

class AuthController extends Controller
{
    public function __construct(
        private readonly SocialAuthService $socialAuth,
        private readonly AvatarImageService $avatarImages,
    ) {}

    public function register(RegisterRequest $request): JsonResponse
    {
        $data = $request->validated();

        $user = DB::transaction(function () use ($data): User {
            $user = User::query()->create([
                'username' => $data['username'],
                'first_name' => $data['first_name'],
                'last_name' => $data['last_name'],
                'email' => $data['email'],
                'password_hash' => Hash::make($data['password']),
                'phone' => $data['phone'] ?? null,
                'role' => $data['role'],
                'account_status' => 'active',
                'registration_date' => now(),
            ]);

            $fullName = trim($data['first_name'].' '.$data['last_name']);

            if ($user->isFarmer()) {
                Farmer::query()->create([
                    'user_id' => $user->user_id,
                    'full_name' => $fullName,
                ]);
            } elseif ($user->isBuyer()) {
                Buyer::query()->create([
                    'user_id' => $user->user_id,
                    'buyer_name' => $fullName,
                    'profile_status' => 'incomplete',
                ]);
            }

            return $user;
        });

        $emailSent = $this->dispatchEmailVerification($user);
        $token = $user->createToken('api-token')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Account registered successfully.',
            'data' => [
                'token' => $token,
                'token_type' => 'Bearer',
                'verification_email_sent' => $emailSent,
                'user' => $user->load(['farmer', 'buyer']),
            ],
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $data = $request->validated();

        $user = User::query()
            ->whereRaw('LOWER(email) = LOWER(?)', [$data['email']])
            ->first();

        if (! $user || $user->password_hash === null || ! Hash::check($data['password'], $user->getAuthPassword())) {
            return response()->json([
                'success' => false,
                'message' => 'The provided credentials are incorrect.',
            ], 401);
        }

        if ($user->account_status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => "Account is {$user->account_status}.",
            ], 403);
        }

        $token = $user->createToken('api-token')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Logged in successfully.',
            'data' => [
                'token' => $token,
                'token_type' => 'Bearer',
                'user' => $user->load(['farmer', 'buyer']),
            ],
        ]);
    }

    public function social(SocialAuthRequest $request): JsonResponse
    {
        return $this->authenticateSocialProvider(
            (string) $request->validated('id_token'),
            (string) $request->validated('provider'),
        );
    }

    public function google(GoogleAuthRequest $request): JsonResponse
    {
        return $this->authenticateSocialProvider(
            (string) $request->validated('id_token'),
            SocialAuthService::PROVIDER_GOOGLE,
        );
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logged out successfully.',
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $request->user()?->load(['farmer', 'buyer']),
        ]);
    }

    public function updateMe(UpdateUserProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $validated = $request->validated();
        unset($validated['avatar']);

        $oldAvatarUrl = $user->avatar_url;
        $newAvatarUrl = null;
        if ($request->hasFile('avatar')) {
            $newAvatarUrl = $this->avatarImages->storeCompressed($request->file('avatar'));
            $validated['avatar_url'] = $newAvatarUrl;
        }

        $user->fill($validated);
        $user->save();

        if ($newAvatarUrl !== null && $oldAvatarUrl !== null && $oldAvatarUrl !== $newAvatarUrl) {
            $this->avatarImages->deleteByUrl($oldAvatarUrl);
        }

        return response()->json([
            'success' => true,
            'message' => 'Profile updated successfully.',
            'data' => $user->refresh()->load(['farmer', 'buyer']),
        ]);
    }

    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        $email = $request->validated('email');
        $user = User::query()
            ->whereRaw('LOWER(email) = LOWER(?)', [$email])
            ->where('account_status', 'active')
            ->first();

        if ($user) {
            $code = str_pad((string) random_int(100000, 999999), 6, '0', STR_PAD_LEFT);

            DB::table('password_reset_tokens')->updateOrInsert(
                ['email' => strtolower($user->email)],
                [
                    'token' => Hash::make($code),
                    'created_at' => now(),
                ],
            );

            Mail::to($user->email)->send(new PasswordResetCodeMail($user, $code));
        }

        return response()->json([
            'success' => true,
            'message' => 'If an account exists for this email, a reset code has been sent.',
        ]);
    }

    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $data = $request->validated();
        $email = strtolower($data['email']);

        $record = DB::table('password_reset_tokens')
            ->whereRaw('LOWER(email) = LOWER(?)', [$email])
            ->first();

        if (! $record || ! Hash::check($data['code'], (string) $record->token)) {
            return response()->json([
                'success' => false,
                'message' => 'Invalid or expired reset code.',
            ], 422);
        }

        $createdAt = Carbon::parse($record->created_at);
        if ($createdAt->addMinutes(15)->isPast()) {
            DB::table('password_reset_tokens')->whereRaw('LOWER(email) = LOWER(?)', [$email])->delete();

            return response()->json([
                'success' => false,
                'message' => 'Reset code has expired. Please request a new one.',
            ], 422);
        }

        $user = User::query()
            ->whereRaw('LOWER(email) = LOWER(?)', [$email])
            ->first();

        if (! $user) {
            return response()->json([
                'success' => false,
                'message' => 'User account not found.',
            ], 404);
        }

        DB::transaction(function () use ($user, $data, $email): void {
            $user->password_hash = Hash::make($data['password']);
            $user->save();
            $user->tokens()->delete();
            DB::table('password_reset_tokens')->whereRaw('LOWER(email) = LOWER(?)', [$email])->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Password has been reset successfully.',
        ]);
    }

    public function sendVerificationCode(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->email_verified_at !== null) {
            return response()->json([
                'success' => true,
                'message' => 'Email is already verified.',
                'data' => $user->load(['farmer', 'buyer']),
            ]);
        }

        $sent = $this->dispatchEmailVerification($user);

        if (! $sent) {
            return response()->json([
                'success' => false,
                'message' => 'Could not send verification email right now. Please check mail settings or try again.',
            ], 502);
        }

        return response()->json([
            'success' => true,
            'message' => 'Verification code sent to your email.',
        ]);
    }

    public function verifyEmailLink(Request $request, int $user, string $hash): Response
    {
        $found = User::query()->find($user);
        if (! $found || ! hash_equals(sha1(strtolower($found->email)), $hash)) {
            return response(
                '<div dir="rtl" style="font-family:Arial,sans-serif;text-align:center;padding:48px;"><h2 style="color:#b91c1c;">رابط التأكيد غير صالح أو منتهي الصلاحية</h2><p>يرجى طلب رابط جديد من تطبيق AgriTech.</p></div>',
                403,
                ['Content-Type' => 'text/html; charset=UTF-8'],
            );
        }

        if ($found->email_verified_at === null) {
            DB::transaction(function () use ($found): void {
                $found->email_verified_at = now();
                $found->save();
                DB::table('email_verification_codes')
                    ->whereRaw('LOWER(email) = LOWER(?)', [strtolower($found->email)])
                    ->delete();
            });
        }

        return response(
            '<div dir="rtl" style="font-family:Arial,sans-serif;text-align:center;padding:48px;max-width:480px;margin:auto;"><h2 style="color:#1b5e20;">✅ تم تأكيد بريدك الإلكتروني بنجاح!</h2><p style="font-size:16px;color:#374151;">يمكنك الآن العودة إلى تطبيق <strong>AgriTech</strong> — سيتم توجيهك تلقائياً إلى الصفحة الرئيسية.</p></div>',
            200,
            ['Content-Type' => 'text/html; charset=UTF-8'],
        );
    }

    private function dispatchEmailVerification(User $user): bool
    {
        $code = str_pad((string) random_int(100000, 999999), 6, '0', STR_PAD_LEFT);
        $now = now();

        DB::table('email_verification_codes')->updateOrInsert(
            ['email' => strtolower($user->email)],
            [
                'code_hash' => Hash::make($code),
                'expires_at' => $now->copy()->addMinutes(15),
                'created_at' => $now,
            ],
        );

        $verificationUrl = URL::temporarySignedRoute(
            'auth.email.verify-link',
            $now->copy()->addMinutes(15),
            [
                'user' => $user->user_id,
                'hash' => sha1(strtolower($user->email)),
            ],
        );

        try {
            Mail::to($user->email)->send(new EmailVerificationCodeMail($user, $code, $verificationUrl));
            Log::info('Email verification mail dispatched via mailer', [
                'mailer' => config('mail.default'),
                'user_id' => $user->user_id,
                'email' => $user->email,
            ]);

            return true;
        } catch (\Throwable $e) {
            Log::error('Failed to send email verification mail', [
                'mailer' => config('mail.default'),
                'user_id' => $user->user_id,
                'email' => $user->email,
                'error' => $e->getMessage(),
            ]);

            return false;
        }
    }

    public function verifyEmailCode(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'size:6'],
        ]);

        $user = $request->user();
        $email = strtolower($user->email);

        $record = DB::table('email_verification_codes')
            ->whereRaw('LOWER(email) = LOWER(?)', [$email])
            ->first();

        if (! $record || ! Hash::check(trim($validated['code']), (string) $record->code_hash)) {
            return response()->json([
                'success' => false,
                'message' => 'Invalid verification code.',
            ], 422);
        }

        if (Carbon::parse($record->expires_at)->isPast()) {
            DB::table('email_verification_codes')->whereRaw('LOWER(email) = LOWER(?)', [$email])->delete();

            return response()->json([
                'success' => false,
                'message' => 'Verification code has expired.',
            ], 422);
        }

        DB::transaction(function () use ($user, $email): void {
            $user->email_verified_at = now();
            $user->save();
            DB::table('email_verification_codes')->whereRaw('LOWER(email) = LOWER(?)', [$email])->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Email verified successfully.',
            'data' => $user->refresh()->load(['farmer', 'buyer']),
        ]);
    }

    public function changePassword(ChangePasswordRequest $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validated();

        if ($user->password_hash !== null && ! Hash::check((string) $data['current_password'], $user->getAuthPassword())) {
            return response()->json([
                'success' => false,
                'message' => 'Current password is incorrect.',
            ], 422);
        }

        $currentTokenId = $user->currentAccessToken()?->id;
        $user->password_hash = Hash::make($data['password']);
        $user->save();

        if ($currentTokenId !== null) {
            $user->tokens()->where('id', '!=', $currentTokenId)->delete();
        }

        return response()->json([
            'success' => true,
            'message' => 'Password changed successfully.',
        ]);
    }

    public function logoutAll(Request $request): JsonResponse
    {
        $request->user()?->tokens()->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logged out from all devices successfully.',
        ]);
    }

    public function updatePreferences(UpdateUserPreferencesRequest $request): JsonResponse
    {
        $user = $request->user();
        $user->fill($request->validated());
        $user->save();

        return response()->json([
            'success' => true,
            'message' => 'Preferences updated successfully.',
            'data' => $user->refresh()->load(['farmer', 'buyer']),
        ]);
    }

    public function deleteMe(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user->password_hash !== null) {
            $validated = $request->validate([
                'password' => ['required', 'string'],
            ]);

            if (! Hash::check($validated['password'], $user->getAuthPassword())) {
                return response()->json([
                    'success' => false,
                    'message' => 'Password is incorrect.',
                ], 422);
            }
        }

        DB::transaction(function () use ($user): void {
            $user->tokens()->delete();
            $user->deviceTokens()->update(['is_active' => false]);
            $user->account_status = 'deactivated';
            $user->save();
            $user->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Account deleted successfully.',
        ]);
    }

    private function authenticateSocialProvider(string $idToken, string $provider): JsonResponse
    {
        try {
            $result = $this->socialAuth->authenticateWithIdToken($idToken, $provider);
        } catch (FirebaseNotConfiguredException) {
            return response()->json([
                'success' => false,
                'message' => 'Social authentication is not configured on the server.',
            ], 503);
        } catch (InvalidFirebaseIdTokenException $e) {
            return response()->json([
                'success' => false,
                'message' => $e->getMessage(),
            ], 401);
        }

        $label = ucfirst($result['provider']);
        $message = $result['created']
            ? "Buyer account created and logged in with {$label} successfully."
            : "Logged in with {$label} successfully.";

        return response()->json([
            'success' => true,
            'message' => $message,
            'data' => [
                'token' => $result['token'],
                'token_type' => 'Bearer',
                'provider' => $result['provider'],
                'user' => $result['user'],
            ],
        ], $result['created'] ? 201 : 200);
    }
}
