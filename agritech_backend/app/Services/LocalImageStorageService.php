<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Unified local Laravel storage service for:
 * - Publicly served farm/product images (`storage/app/public/...` via `/storage/...`)
 * - Private, non-public diagnosis images (`storage/app/private/diagnoses/...`)
 */
class LocalImageStorageService
{
    public const PRIVATE_PREFIX = 'private:';

    public function storePublicProductImage(UploadedFile $file): string
    {
        $ext = strtolower($file->getClientOriginalExtension() ?: $file->extension() ?: 'jpg');
        if (! in_array($ext, ['jpg', 'jpeg', 'png', 'webp'], true)) {
            $ext = 'jpg';
        }
        $relativePath = 'products/'.Str::uuid()->toString().'.'.$ext;
        Storage::disk('public')->putFileAs('products', $file, basename($relativePath));

        return '/storage/'.$relativePath;
    }

    public function deletePublicByUrl(?string $imageUrl): void
    {
        if (! is_string($imageUrl) || ! str_starts_with($imageUrl, '/storage/')) {
            return;
        }

        $relativePath = substr($imageUrl, strlen('/storage/'));
        if ($relativePath !== '' && ! str_contains($relativePath, '..')) {
            Storage::disk('public')->delete($relativePath);
        }
    }

    /**
     * Stores diagnosis leaf images strictly in Laravel's private local disk
     * (`storage/app/private/diagnoses/...`), never inside `storage/app/public`.
     */
    public function storePrivateDiagnosisImage(UploadedFile $file): string
    {
        $ext = strtolower($file->getClientOriginalExtension() ?: $file->extension() ?: 'jpg');
        if (! in_array($ext, ['jpg', 'jpeg', 'png', 'webp'], true)) {
            $ext = 'jpg';
        }
        $filename = Str::uuid()->toString().'.'.$ext;
        Storage::disk('local')->putFileAs('diagnoses', $file, $filename);

        return self::PRIVATE_PREFIX.'diagnoses/'.$filename;
    }

    public function resolvePrivateRelativePath(?string $storedValue): ?string
    {
        if (! is_string($storedValue) || ! str_starts_with($storedValue, self::PRIVATE_PREFIX)) {
            return null;
        }

        $relative = substr($storedValue, strlen(self::PRIVATE_PREFIX));
        if ($relative === '' || str_contains($relative, '..')) {
            return null;
        }

        return $relative;
    }

    public function deletePrivateDiagnosisImage(?string $storedValue): void
    {
        $relative = $this->resolvePrivateRelativePath($storedValue);
        if ($relative !== null) {
            Storage::disk('local')->delete($relative);
        }
    }
}
