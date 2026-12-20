<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class AvatarImageService
{
    private const MAX_DIMENSION = 512;

    private const JPEG_QUALITY = 82;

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
                    $relativePath = 'avatars/'.Str::uuid()->toString().'.jpg';
                    $disk->put($relativePath, $jpegBytes);

                    return '/storage/'.$relativePath;
                }
            }
        }

        $extension = $file->getClientOriginalExtension() ?: 'jpg';
        $relativePath = 'avatars/'.Str::uuid()->toString().'.'.strtolower($extension);
        $disk->putFileAs('avatars', $file, basename($relativePath));

        return '/storage/'.$relativePath;
    }

    public function deleteByUrl(?string $imageUrl): void
    {
        if (! is_string($imageUrl) || $imageUrl === '') {
            return;
        }

        if (str_starts_with($imageUrl, '/storage/')) {
            $relative = substr($imageUrl, strlen('/storage/'));
            if ($relative !== '' && ! str_contains($relative, '..')) {
                Storage::disk('public')->delete($relative);
            }
        }
    }

    private function targetDimensions(int $width, int $height): array
    {
        if ($width <= self::MAX_DIMENSION && $height <= self::MAX_DIMENSION) {
            return [$width, $height];
        }

        if ($width >= $height) {
            $ratio = self::MAX_DIMENSION / max(1, $width);

            return [self::MAX_DIMENSION, max(1, (int) round($height * $ratio))];
        }

        $ratio = self::MAX_DIMENSION / max(1, $height);

        return [max(1, (int) round($width * $ratio)), self::MAX_DIMENSION];
    }

    private function applyExifOrientation(\GdImage $image, string $path): \GdImage
    {
        if (! function_exists('exif_read_data')) {
            return $image;
        }

        $exif = @exif_read_data($path);
        $orientation = is_array($exif) ? ($exif['Orientation'] ?? 1) : 1;

        return match ((int) $orientation) {
            3 => imagerotate($image, 180, 0) ?: $image,
            6 => imagerotate($image, -90, 0) ?: $image,
            8 => imagerotate($image, 90, 0) ?: $image,
            default => $image,
        };
    }
}
