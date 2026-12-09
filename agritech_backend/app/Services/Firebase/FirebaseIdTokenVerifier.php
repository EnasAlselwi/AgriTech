<?php

namespace App\Services\Firebase;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Firebase Admin-compatible server-side RS256 ID token verifier.
 *
 * Verifies header algorithm/kid, RS256 cryptographic signature against Google's
 * official Firebase Auth X.509 certificates, issuer, audience, expiration,
 * issued-at, subject (UID), and email claims.
 */
class FirebaseIdTokenVerifier implements FirebaseIdTokenVerifierInterface
{
    public const CERTS_URL = 'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

    private const CACHE_KEY = 'firebase_auth_public_x509_certs';

    private const CLOCK_SKEW_LEEWAY_SECONDS = 60;

    private const ALLOWED_SIGN_IN_PROVIDERS = [
        'google.com',
        'facebook.com',
    ];

    public function verifyIdToken(string $idToken): array
    {
        $projectId = trim((string) config('firebase.project_id', ''));
        if ($projectId === '') {
            throw new FirebaseNotConfiguredException(
                'FIREBASE_PROJECT_ID is not configured on the server.'
            );
        }

        $segments = explode('.', trim($idToken));
        if (count($segments) !== 3) {
            throw new InvalidFirebaseIdTokenException('Malformed Firebase ID token.');
        }

        [$headerB64, $payloadB64, $signatureB64] = $segments;

        $header = $this->decodeJsonSegment($headerB64, 'header');
        $payload = $this->decodeJsonSegment($payloadB64, 'payload');
        $signature = $this->base64UrlDecode($signatureB64);

        if ($signature === false || $signature === '') {
            throw new InvalidFirebaseIdTokenException('Invalid Firebase ID token signature encoding.');
        }

        if (($header['alg'] ?? null) !== 'RS256') {
            throw new InvalidFirebaseIdTokenException('Unsupported Firebase ID token signing algorithm.');
        }

        $kid = $header['kid'] ?? null;
        if (! is_string($kid) || trim($kid) === '') {
            throw new InvalidFirebaseIdTokenException('Firebase ID token is missing key identifier (kid).');
        }

        $certs = $this->getPublicCertificates();
        if (! isset($certs[$kid])) {
            // Refresh once in case Google rotated keys since cache population
            Cache::forget(self::CACHE_KEY);
            $certs = $this->getPublicCertificates();
        }

        if (! isset($certs[$kid]) || ! is_string($certs[$kid])) {
            throw new InvalidFirebaseIdTokenException('Unable to find matching Firebase public certificate for token.');
        }

        $publicKey = openssl_pkey_get_public($certs[$kid]);
        if ($publicKey === false) {
            throw new InvalidFirebaseIdTokenException('Failed to parse Firebase public verification certificate.');
        }

        $verified = openssl_verify(
            "{$headerB64}.{$payloadB64}",
            $signature,
            $publicKey,
            OPENSSL_ALGO_SHA256,
        );

        if ($verified !== 1) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token signature verification failed.');
        }

        $now = time();

        $exp = $payload['exp'] ?? null;
        if (! is_int($exp) || $exp <= ($now - self::CLOCK_SKEW_LEEWAY_SECONDS)) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token has expired.');
        }

        $iat = $payload['iat'] ?? null;
        if (! is_int($iat) || $iat > ($now + self::CLOCK_SKEW_LEEWAY_SECONDS)) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token issued-at (iat) claim is invalid.');
        }

        if (isset($payload['auth_time']) && (! is_int($payload['auth_time']) || $payload['auth_time'] > ($now + self::CLOCK_SKEW_LEEWAY_SECONDS))) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token auth_time claim is invalid.');
        }

        $aud = $payload['aud'] ?? null;
        if ($aud !== $projectId) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token audience does not match this project.');
        }

        $expectedIssuer = "https://securetoken.google.com/{$projectId}";
        $iss = $payload['iss'] ?? null;
        if ($iss !== $expectedIssuer) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token issuer is invalid.');
        }

        $sub = $payload['sub'] ?? null;
        if (! is_string($sub) || trim($sub) === '' || strlen($sub) > 128) {
            throw new InvalidFirebaseIdTokenException('Firebase ID token subject (UID) is invalid.');
        }

        $signInProvider = is_array($payload['firebase'] ?? null)
            ? ($payload['firebase']['sign_in_provider'] ?? null)
            : null;

        if (! is_string($signInProvider) || ! in_array($signInProvider, self::ALLOWED_SIGN_IN_PROVIDERS, true)) {
            throw new InvalidFirebaseIdTokenException('Only Google and Facebook Firebase ID tokens are supported.');
        }

        $rawEmail = $payload['email'] ?? null;
        $email = null;
        if ($rawEmail !== null) {
            $normalizedEmail = is_string($rawEmail) ? strtolower(trim($rawEmail)) : '';
            if ($normalizedEmail !== '') {
                if (filter_var($normalizedEmail, FILTER_VALIDATE_EMAIL) === false) {
                    throw new InvalidFirebaseIdTokenException('Firebase ID token contains an invalid email address.');
                }
                $email = $normalizedEmail;
            }
        }

        return [
            'uid' => trim($sub),
            'email' => $email,
            'email_verified' => ($payload['email_verified'] ?? false) === true,
            'name' => is_string($payload['name'] ?? null) ? trim($payload['name']) : null,
            'given_name' => is_string($payload['given_name'] ?? null) ? trim($payload['given_name']) : null,
            'family_name' => is_string($payload['family_name'] ?? null) ? trim($payload['family_name']) : null,
            'picture' => is_string($payload['picture'] ?? null) ? trim($payload['picture']) : null,
            'sign_in_provider' => $signInProvider,
        ];
    }

    /**
     * Fetch and cache Google's official Firebase Auth public X.509 certificates.
     *
     * @return array<string, string>
     */
    private function getPublicCertificates(): array
    {
        $cached = Cache::get(self::CACHE_KEY);
        if (is_array($cached) && $cached !== []) {
            return $cached;
        }

        $response = Http::timeout((int) config('firebase.http.timeout_seconds', 10))
            ->retry(
                (int) config('firebase.http.retry_times', 3),
                (int) config('firebase.http.retry_sleep_ms', 200),
            )
            ->get(self::CERTS_URL);

        if (! $response->successful()) {
            Log::error('Failed to retrieve Firebase public signing certificates.', [
                'status' => $response->status(),
            ]);

            throw new InvalidFirebaseIdTokenException('Unable to retrieve Firebase verification certificates.');
        }

        $certs = $response->json();
        if (! is_array($certs) || $certs === []) {
            throw new InvalidFirebaseIdTokenException('Firebase verification certificates response was empty.');
        }

        $ttl = $this->parseMaxAge((string) $response->header('Cache-Control', ''));
        Cache::put(self::CACHE_KEY, $certs, $ttl);

        return $certs;
    }

    private function parseMaxAge(string $cacheControl): int
    {
        if (preg_match('/max-age=(\d+)/i', $cacheControl, $matches) === 1) {
            return max(60, min((int) $matches[1], 86400));
        }

        return 3600;
    }

    /**
     * @return array<string, mixed>
     */
    private function decodeJsonSegment(string $segment, string $label): array
    {
        $decoded = $this->base64UrlDecode($segment);
        if ($decoded === false) {
            throw new InvalidFirebaseIdTokenException("Invalid base64url encoding in Firebase token {$label}.");
        }

        $json = json_decode($decoded, true);
        if (! is_array($json)) {
            throw new InvalidFirebaseIdTokenException("Invalid JSON in Firebase token {$label}.");
        }

        return $json;
    }

    private function base64UrlDecode(string $data): string|false
    {
        $remainder = strlen($data) % 4;
        if ($remainder > 0) {
            $data .= str_repeat('=', 4 - $remainder);
        }

        return base64_decode(strtr($data, '-_', '+/'), true);
    }
}
