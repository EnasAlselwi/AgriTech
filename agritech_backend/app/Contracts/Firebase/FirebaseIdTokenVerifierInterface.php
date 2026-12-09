<?php

namespace App\Contracts\Firebase;

use App\Services\Firebase\FirebaseNotConfiguredException;
use App\Services\Firebase\InvalidFirebaseIdTokenException;

interface FirebaseIdTokenVerifierInterface
{
    /**
     * Verify a Firebase Authentication ID token server-side and return verified identity claims.
     *
     * @return array{
     *     uid: string,
     *     email: ?string,
     *     email_verified: bool,
     *     name: ?string,
     *     given_name: ?string,
     *     family_name: ?string,
     *     picture: ?string,
     *     sign_in_provider: ?string
     * }
     *
     * @throws FirebaseNotConfiguredException
     * @throws InvalidFirebaseIdTokenException
     */
    public function verifyIdToken(string $idToken): array;
}
