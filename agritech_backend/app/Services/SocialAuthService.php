<?php

namespace App\Services;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use App\Models\Buyer;
use App\Models\Farmer;
use App\Models\User;
use App\Services\Firebase\InvalidFirebaseIdTokenException;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;

class SocialAuthService
{
    public const PROVIDER_GOOGLE = 'google';

    public const PROVIDER_FACEBOOK = 'facebook';

    /** @var array<string, string> */
    public const FIREBASE_PROVIDER_MAP = [
        self::PROVIDER_GOOGLE => 'google.com',
        self::PROVIDER_FACEBOOK => 'facebook.com',
    ];

    public function __construct(
        private readonly FirebaseIdTokenVerifierInterface $verifier,
    ) {}

    /**
     * Authenticate or register via a server-verified Firebase Social ID Token.
     * - Mobile app (`clientPlatform === 'mobile'`) with Google: farmer-only for new accounts;
     *   existing active farmers link cleanly; existing buyer accounts are NOT converted and
     *   receive 403 directing them to the web marketplace.
     * - Web marketplace (`clientPlatform !== 'mobile'`): preserves buyer registration & login.
     * - Administrators are strictly forbidden from ALL social authentication.
     * - Facebook behavior remains unchanged.
     *
     * @return array{user: User, token: string, provider: string, created: bool, linked: bool}
     */
    public function authenticateWithIdToken(
        string $idToken,
        ?string $expectedProvider = null,
        string $clientPlatform = 'web',
    ): array {
        $isMobile = strtolower(trim($clientPlatform)) === 'mobile';
        if ($expectedProvider !== null) {
            $expectedProvider = strtolower(trim($expectedProvider));
            if (! array_key_exists($expectedProvider, self::FIREBASE_PROVIDER_MAP)) {
                throw new InvalidFirebaseIdTokenException(
                    "Unsupported social authentication provider '{$expectedProvider}'. Only google and facebook are supported."
                );
            }
        }

        $claims = $this->verifier->verifyIdToken($idToken);

        $tokenFirebaseProvider = is_string($claims['sign_in_provider'] ?? null)
            ? strtolower(trim($claims['sign_in_provider']))
            : '';

        $resolvedProvider = array_search($tokenFirebaseProvider, self::FIREBASE_PROVIDER_MAP, true);
        if ($resolvedProvider === false) {
            throw new InvalidFirebaseIdTokenException(
                'Unsupported Firebase sign-in provider. Only Google (google.com) and Facebook (facebook.com) are supported.'
            );
        }

        if ($expectedProvider !== null && $resolvedProvider !== $expectedProvider) {
            throw new InvalidFirebaseIdTokenException(
                "Firebase ID token provider '{$tokenFirebaseProvider}' does not match requested provider '{$expectedProvider}'."
            );
        }

        $firebaseUid = trim((string) ($claims['uid'] ?? ''));
        if ($firebaseUid === '') {
            throw new InvalidFirebaseIdTokenException('Verified Firebase UID is required.');
        }

        $email = is_string($claims['email'] ?? null) ? strtolower(trim($claims['email'])) : '';
        $emailVerified = ($claims['email_verified'] ?? false) === true;

        if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false || ! $emailVerified) {
            $providerLabel = $resolvedProvider === self::PROVIDER_FACEBOOK ? 'Facebook' : 'Google';
            $nextStep = $resolvedProvider === self::PROVIDER_FACEBOOK
                ? 'Please verify your email address on Facebook and grant email permission, or sign in with email and password.'
                : 'Please verify your Google account email address, or sign in with email and password.';

            throw new AuthorizationException(
                "A verified email address from {$providerLabel} is required to sign in. {$nextStep}"
            );
        }

        $result = DB::transaction(function () use ($firebaseUid, $email, $claims, $resolvedProvider, $isMobile): array {
            $userByUid = User::query()
                ->where('firebase_uid', $firebaseUid)
                ->first();

            $userByEmail = User::query()
                ->whereRaw('LOWER(email) = LOWER(?)', [$email])
                ->first();

            // Case 1: Firebase UID already linked to an account
            if ($userByUid !== null) {
                if ($userByEmail !== null && $userByEmail->user_id !== $userByUid->user_id) {
                    throw new ConflictHttpException('Social account conflicts with an existing account email.');
                }

                $this->assertEligibleForProvider($userByUid, $resolvedProvider, $isMobile);
                if ($userByUid->isBuyer()) {
                    $this->ensureBuyerProfile($userByUid);
                }

                return [
                    'user' => $userByUid->refresh(),
                    'created' => false,
                    'linked' => false,
                ];
            }

            // Case 2: Verified email matches an existing account
            if ($userByEmail !== null) {
                $this->assertEligibleForProvider($userByEmail, $resolvedProvider, $isMobile);

                if ($userByEmail->firebase_uid !== null && $userByEmail->firebase_uid !== $firebaseUid) {
                    throw new ConflictHttpException('This account is already linked to a different social identity.');
                }

                $userByEmail->firebase_uid = $firebaseUid;
                $userByEmail->save();

                if ($userByEmail->isBuyer()) {
                    $this->ensureBuyerProfile($userByEmail);
                }

                return [
                    'user' => $userByEmail->refresh(),
                    'created' => false,
                    'linked' => true,
                ];
            }

            // Case 3: Auto-create new account (never admin; farmer on mobile Google, buyer on web marketplace)
            $createAsFarmer = $isMobile && $resolvedProvider === self::PROVIDER_GOOGLE;
            $roleFallback = $createAsFarmer ? 'Farmer' : 'Buyer';
            [$firstName, $lastName] = $this->extractNames($claims, $email, $resolvedProvider, $roleFallback);
            $username = $this->generateUniqueUsername($email, strtolower($roleFallback));

            $user = User::query()->create([
                'username' => $username,
                'first_name' => $firstName,
                'last_name' => $lastName,
                'email' => $email,
                'password_hash' => null,
                'phone' => null,
                'firebase_uid' => $firebaseUid,
                'role' => $createAsFarmer ? 'farmer' : 'buyer',
                'account_status' => 'active',
                'registration_date' => now(),
                'email_verified_at' => $createAsFarmer ? now() : null,
            ]);

            if ($createAsFarmer) {
                Farmer::query()->create([
                    'user_id' => $user->user_id,
                    'full_name' => trim("{$firstName} {$lastName}"),
                ]);
            } else {
                Buyer::query()->create([
                    'user_id' => $user->user_id,
                    'buyer_name' => trim("{$firstName} {$lastName}"),
                    'profile_status' => 'incomplete',
                ]);
            }

            return [
                'user' => $user->refresh(),
                'created' => true,
                'linked' => false,
            ];
        });

        /** @var User $user */
        $user = $result['user'];
        $token = $user->createToken('api-token')->plainTextToken;

        return [
            'user' => $user->load(['farmer', 'buyer']),
            'token' => $token,
            'provider' => $resolvedProvider,
            'created' => $result['created'],
            'linked' => $result['linked'],
        ];
    }

    private function assertEligibleForProvider(
        User $user,
        string $provider,
        bool $isMobile = false,
    ): void {
        if ($user->isAdmin()) {
            throw new AuthorizationException('Social authentication is not permitted for administrator accounts.');
        }

        if ($provider === self::PROVIDER_GOOGLE) {
            if ($isMobile && $user->isBuyer()) {
                throw new AuthorizationException(
                    'Buyer accounts use the web marketplace. This mobile app is for farmers only.'
                );
            }
            if (! $user->isBuyer() && ! $user->isFarmer()) {
                throw new AuthorizationException('Google authentication is supported for farmer and buyer accounts only.');
            }
        } else {
            if (! $user->isBuyer()) {
                throw new AuthorizationException('Social authentication is supported for buyer accounts only.');
            }
        }

        if ($user->account_status !== 'active') {
            throw new AuthorizationException("Account is {$user->account_status}.");
        }
    }

    private function ensureBuyerProfile(User $user): void
    {
        Buyer::query()->firstOrCreate(
            ['user_id' => $user->user_id],
            [
                'buyer_name' => trim("{$user->first_name} {$user->last_name}"),
                'profile_status' => 'incomplete',
            ],
        );
    }

    /**
     * @param  array<string, mixed>  $claims
     * @return array{0: string, 1: string}
     */
    private function extractNames(array $claims, string $email, string $provider, string $fallbackLast = 'Buyer'): array
    {
        $given = trim((string) ($claims['given_name'] ?? ''));
        $family = trim((string) ($claims['family_name'] ?? ''));

        if ($given !== '' && $family !== '') {
            return [Str::limit($given, 80, ''), Str::limit($family, 80, '')];
        }

        $fullName = trim((string) ($claims['name'] ?? ''));
        if ($fullName !== '') {
            $parts = preg_split('/\s+/', $fullName, 2) ?: [];
            $first = trim($parts[0] ?? '');
            $last = trim($parts[1] ?? '');

            if ($first !== '') {
                return [
                    Str::limit($first, 80, ''),
                    Str::limit($last !== '' ? $last : $fallbackLast, 80, ''),
                ];
            }
        }

        $fallbackPrefix = strtolower($fallbackLast);
        $localPart = trim(strstr($email, '@', true) ?: "{$provider}_{$fallbackPrefix}");
        $cleanLocal = preg_replace('/[^A-Za-z0-9]+/', ' ', $localPart) ?: Str::title($provider);
        $first = trim($cleanLocal) !== '' ? Str::title(trim($cleanLocal)) : Str::title($provider);

        return [Str::limit($first, 80, ''), $fallbackLast];
    }

    private function generateUniqueUsername(string $email, string $fallbackPrefix = 'buyer'): string
    {
        $localPart = strstr($email, '@', true) ?: $fallbackPrefix;
        $base = strtolower((string) preg_replace('/[^a-zA-Z0-9_]/', '_', $localPart));
        $base = trim((string) preg_replace('/_+/', '_', $base), '_');

        if (strlen($base) < 3) {
            $base = "{$fallbackPrefix}_{$base}";
        }

        $base = substr($base, 0, 48);
        $candidate = $base;

        while (User::query()->where('username', $candidate)->exists()) {
            $suffix = '_'.strtolower(Str::random(6));
            $candidate = substr($base, 0, 60 - strlen($suffix)).$suffix;
        }

        return $candidate;
    }
}
