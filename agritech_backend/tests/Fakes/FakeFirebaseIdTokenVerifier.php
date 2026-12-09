<?php

namespace Tests\Fakes;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use App\Services\Firebase\InvalidFirebaseIdTokenException;

class FakeFirebaseIdTokenVerifier implements FirebaseIdTokenVerifierInterface
{
    /** @var array<string, array<string, mixed>> */
    public array $tokens = [];

    /** @var array<int, string> */
    public array $verifiedTokens = [];

    /**
     * @param  array<string, mixed>  $claims
     */
    public function registerToken(string $idToken, array $claims): void
    {
        $hasEmailKey = array_key_exists('email', $claims);
        $rawEmail = $hasEmailKey ? $claims['email'] : 'buyer@example.com';
        $normalizedEmail = is_string($rawEmail) && trim($rawEmail) !== ''
            ? strtolower(trim($rawEmail))
            : null;

        $this->tokens[$idToken] = [
            'uid' => $claims['uid'] ?? 'firebase-uid-default',
            'email' => $normalizedEmail,
            'email_verified' => $claims['email_verified'] ?? true,
            'name' => $claims['name'] ?? 'Social Buyer',
            'given_name' => $claims['given_name'] ?? null,
            'family_name' => $claims['family_name'] ?? null,
            'picture' => $claims['picture'] ?? null,
            'sign_in_provider' => $claims['sign_in_provider'] ?? 'google.com',
        ];
    }

    public function verifyIdToken(string $idToken): array
    {
        $this->verifiedTokens[] = $idToken;

        if (! isset($this->tokens[$idToken])) {
            throw new InvalidFirebaseIdTokenException('Invalid or unknown Firebase ID token.');
        }

        return $this->tokens[$idToken];
    }
}
