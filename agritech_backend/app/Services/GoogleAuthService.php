<?php

namespace App\Services;

use App\Models\User;

/**
 * Backwards-compatible Google authentication facade delegating to the unified SocialAuthService.
 */
class GoogleAuthService
{
    public function __construct(
        private readonly SocialAuthService $socialAuth,
    ) {}

    /**
     * Authenticate or register a buyer via a server-verified Firebase Google ID token.
     *
     * @return array{user: User, token: string, provider: string, created: bool, linked: bool}
     */
    public function authenticateWithIdToken(string $idToken): array
    {
        return $this->socialAuth->authenticateWithIdToken(
            $idToken,
            SocialAuthService::PROVIDER_GOOGLE,
        );
    }
}
