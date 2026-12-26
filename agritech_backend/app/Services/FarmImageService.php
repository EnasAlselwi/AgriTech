<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class FarmImageService
{
    private const MAX_DIMENSION = 1280;

    private const JPEG_QUALITY = 75;

    /**
     * Compress and store a single farm image on the public disk.
     * Returns the relative public URL path (e.g. /storage/farms/<uuid>.jpg).
     */
    public function storeCompressed(UploadedFile $file): string
    {
        $disk = Storage::disk('public');

        if (extension_loaded('gd') && function_exists('imagecreatefromstring')) {
            $raw = @file_get_contents($file->getRealPath());
            $source = $raw !== false ? @imagecreatefromstring($raw) : false;

            if ($source !== false) {
                $source = $this->applyExifOrientation($source, $file->getRealPath());

                $origWidth = imagesx($source);
                $origHeight = imagesy($source);
                [$targetWidth, $targetHeight] = $this->targetDimensions($origWidth, $origHeight);

                $canvas = imagecreatetruecolor($targetWidth, $targetHeight);
                // Fill white background for PNG/WebP transparency before JPEG encoding
                $white = imagecolorallocate($canvas, 255, 255, 255);
                imagefill($canvas, 0, 0, $white);
                imagecopyresampled(
                    $canvas,
                    $source,
                    0,
                    0,
                    0,
                    0,
                    $targetWidth,
                    $targetHeight,
                    $origWidth,
                    $origHeight
                );

                ob_start();
                imagejpeg($canvas, null, self::JPEG_QUALITY);
                $jpegBytes = ob_get_clean();

                imagedestroy($canvas);
                imagedestroy($source);

                if (is_string($jpegBytes) && $jpegBytes !== '') {
                    $relativePath = 'farms/'.Str::uuid()->toString().'.jpg';
                    $disk->put($relativePath, $jpegBytes);

                    return '/storage/'.$relativePath;
                }
            }
        }

        $relativePath = $file->store('farms', 'public');

        return '/storage/'.$relativePath;
    }

    public function deleteByUrl(?string $imageUrl): void
    {
        if (! is_string($imageUrl) || ! str_starts_with($imageUrl, '/storage/')) {
            return;
        }

        $relativePath = substr($imageUrl, strlen('/storage/'));
        if ($relativePath !== '' && ! str_contains($relativePath, '..') && ! str_contains($relativePath, '\\')) {
            Storage::disk('public')->delete($relativePath);
        }
    }

    /**
     * @return array{0: int, 1: int}
     */
    private function targetDimensions(int $width, int $height): array
    {
        if ($width <= self::MAX_DIMENSION && $height <= self::MAX_DIMENSION) {
            return [$width, $height];
        }

        if ($width >= $height) {
            $newWidth = self::MAX_DIMENSION;
            $newHeight = max(1, (int) round($height * (self::MAX_DIMENSION / $width)));
        } else {
            $newHeight = self::MAX_DIMENSION;
            $newWidth = max(1, (int) round($width * (self::MAX_DIMENSION / $height)));
        }

        return [$newWidth, $newHeight];
    }

    private function applyExifOrientation(\GdImage $image, string $path): \GdImage
    {
        if (! function_exists('exif_read_data')) {
            return $image;
        }

        $exif = @exif_read_data($path);
        $orientation = is_array($exif) ? ($exif['Orientation'] ?? null) : null;

        return match ($orientation) {
            3 => imagerotate($image, 180, 0) ?: $image,
            6 => imagerotate($image, -90, 0) ?: $image,
            8 => imagerotate($image, 90, 0) ?: $image,
            default => $image,
        };
    }
}
