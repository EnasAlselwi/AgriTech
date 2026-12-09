<?php

namespace App\Services\Firebase;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class FirebaseAccessTokenProvider
{
    private const TOKEN_URI = 'https://oauth2.googleapis.com/token';

    public function isConfigured(): bool
    {
        $path = (string) config('firebase.credentials_path', '');

        return $path !== '' && is_file($path) && is_readable($path);
    }

    /**
     * Obtain a Google OAuth2 access token using the server-side Firebase service account JSON.
     * Throws FirebaseNotConfiguredException if credentials are absent — never fabricates a live connection.
     */
    public function getAccessToken(array $scopes): string
    {
        $path = (string) config('firebase.credentials_path', '');

        if ($path === '' || ! is_file($path) || ! is_readable($path)) {
            throw new FirebaseNotConfiguredException(
                'Firebase service-account credentials file is not configured or unreadable. Set FIREBASE_CREDENTIALS in server .env.'
            );
        }

        $credentials = json_decode((string) file_get_contents($path), true);
        if (! is_array($credentials) || empty($credentials['client_email']) || empty($credentials['private_key'])) {
            throw new FirebaseNotConfiguredException('Firebase service-account credentials JSON is malformed.');
        }

        sort($scopes);
        $cacheKey = 'firebase_oauth_token_'.hash('sha256', $credentials['client_email'].'|'.implode(' ', $scopes));

        return Cache::remember($cacheKey, 3000, function () use ($credentials, $scopes): string {
            $now = time();
            $header = $this->base64UrlEncode((string) json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
            $claimSet = $this->base64UrlEncode((string) json_encode([
                'iss' => $credentials['client_email'],
                'scope' => implode(' ', $scopes),
                'aud' => $credentials['token_uri'] ?? self::TOKEN_URI,
                'iat' => $now,
                'exp' => $now + 3600,
            ]));

            $signingInput = "{$header}.{$claimSet}";
            $signature = '';
            $signed = openssl_sign($signingInput, $signature, $credentials['private_key'], OPENSSL_ALGO_SHA256);

            if (! $signed) {
                throw new FirebaseNotConfiguredException('Unable to sign Firebase OAuth2 JWT with configured private key.');
            }

            $jwt = $signingInput.'.'.$this->base64UrlEncode($signature);

            $response = Http::timeout((int) config('firebase.http.timeout_seconds', 10))
                ->retry(
                    (int) config('firebase.http.retry_times', 3),
                    (int) config('firebase.http.retry_sleep_ms', 200),
                )
                ->asForm()
                ->post($credentials['token_uri'] ?? self::TOKEN_URI, [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion' => $jwt,
                ]);

            if (! $response->successful() || empty($response->json('access_token'))) {
                Log::error('Firebase OAuth2 token exchange failed.', [
                    'status' => $response->status(),
                ]);
                throw new FirebaseNotConfiguredException('Failed to obtain Firebase OAuth2 access token.');
            }

            return (string) $response->json('access_token');
        });
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }
}
