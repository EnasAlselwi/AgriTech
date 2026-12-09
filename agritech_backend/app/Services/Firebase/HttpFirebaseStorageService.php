<?php

namespace App\Services\Firebase;

use App\Contracts\Firebase\FirebaseStorageInterface;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class HttpFirebaseStorageService implements FirebaseStorageInterface
{
    private const SCOPE = 'https://www.googleapis.com/auth/devstorage.read_write';

    public function __construct(
        private readonly FirebaseAccessTokenProvider $tokens,
    ) {}

    public function uploadProductImage(string $localPath, int $productId, string $filename, string $contentType = 'image/jpeg'): array
    {
        $safeName = basename($filename);
        $objectPath = "products/{$productId}/{$safeName}";

        return $this->uploadObject($localPath, $objectPath, $contentType, 'public');
    }

    public function uploadDiagnosisImage(string $localPath, int $farmId, string $filename, string $contentType = 'image/jpeg'): array
    {
        $safeName = basename($filename);
        $objectPath = "diagnoses/{$farmId}/{$safeName}";

        return $this->uploadObject($localPath, $objectPath, $contentType, 'private');
    }

    public function deleteObject(string $objectPath): bool
    {
        $bucket = $this->requireBucket();
        $accessToken = $this->tokens->getAccessToken([self::SCOPE]);
        $encoded = rawurlencode($objectPath);

        try {
            $response = Http::withToken($accessToken)
                ->timeout((int) config('firebase.http.timeout_seconds', 10))
                ->retry(
                    (int) config('firebase.http.retry_times', 3),
                    (int) config('firebase.http.retry_sleep_ms', 200),
                )
                ->delete("https://storage.googleapis.com/storage/v1/b/{$bucket}/o/{$encoded}");

            if ($response->successful() || $response->status() === 404) {
                return true;
            }

            Log::warning('Firebase Storage object deletion returned non-success status.', [
                'object_path' => $objectPath,
                'status' => $response->status(),
            ]);

            return false;
        } catch (Throwable $e) {
            Log::error('Firebase Storage object deletion failed.', [
                'object_path' => $objectPath,
                'error' => $e->getMessage(),
            ]);

            return false;
        }
    }

    /**
     * @return array{object_path: string, url: string, visibility: string}
     */
    private function uploadObject(string $localPath, string $objectPath, string $contentType, string $visibility): array
    {
        $bucket = $this->requireBucket();
        $accessToken = $this->tokens->getAccessToken([self::SCOPE]);

        if (! is_file($localPath) || ! is_readable($localPath)) {
            throw new \InvalidArgumentException("Local file '{$localPath}' cannot be read.");
        }

        $body = (string) file_get_contents($localPath);
        $encoded = rawurlencode($objectPath);

        try {
            $response = Http::withToken($accessToken)
                ->timeout((int) config('firebase.http.timeout_seconds', 10))
                ->retry(
                    (int) config('firebase.http.retry_times', 3),
                    (int) config('firebase.http.retry_sleep_ms', 200),
                )
                ->withBody($body, $contentType)
                ->post("https://storage.googleapis.com/upload/storage/v1/b/{$bucket}/o?uploadType=media&name={$encoded}");

            if (! $response->successful()) {
                Log::error('Firebase Storage upload failed.', [
                    'object_path' => $objectPath,
                    'status' => $response->status(),
                ]);
                throw new \RuntimeException("Firebase Storage upload failed with HTTP {$response->status()}.");
            }

            $url = $visibility === 'public'
                ? "https://storage.googleapis.com/{$bucket}/{$objectPath}"
                : "gs://{$bucket}/{$objectPath}";

            return [
                'object_path' => $objectPath,
                'url' => $url,
                'visibility' => $visibility,
            ];
        } catch (Throwable $e) {
            Log::error('Firebase Storage upload exception.', [
                'object_path' => $objectPath,
                'error' => $e->getMessage(),
            ]);
            throw $e;
        }
    }

    private function requireBucket(): string
    {
        $bucket = (string) config('firebase.storage_bucket', '');
        if ($bucket === '') {
            throw new FirebaseNotConfiguredException('FIREBASE_STORAGE_BUCKET is not configured.');
        }

        return $bucket;
    }
}
