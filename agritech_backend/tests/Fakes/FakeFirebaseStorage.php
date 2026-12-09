<?php

namespace Tests\Fakes;

use App\Contracts\Firebase\FirebaseStorageInterface;

class FakeFirebaseStorage implements FirebaseStorageInterface
{
    /** @var array<string, array{object_path: string, url: string, visibility: string, content_type: string}> */
    public array $objects = [];

    public function uploadProductImage(string $localPath, int $productId, string $filename, string $contentType = 'image/jpeg'): array
    {
        $objectPath = "products/{$productId}/".basename($filename);
        $entry = [
            'object_path' => $objectPath,
            'url' => "https://storage.googleapis.com/fake-bucket/{$objectPath}",
            'visibility' => 'public',
            'content_type' => $contentType,
        ];
        $this->objects[$objectPath] = $entry;

        return [
            'object_path' => $entry['object_path'],
            'url' => $entry['url'],
            'visibility' => $entry['visibility'],
        ];
    }

    public function uploadDiagnosisImage(string $localPath, int $farmId, string $filename, string $contentType = 'image/jpeg'): array
    {
        $objectPath = "diagnoses/{$farmId}/".basename($filename);
        $entry = [
            'object_path' => $objectPath,
            'url' => "gs://fake-bucket/{$objectPath}",
            'visibility' => 'private',
            'content_type' => $contentType,
        ];
        $this->objects[$objectPath] = $entry;

        return [
            'object_path' => $entry['object_path'],
            'url' => $entry['url'],
            'visibility' => $entry['visibility'],
        ];
    }

    public function deleteObject(string $objectPath): bool
    {
        unset($this->objects[$objectPath]);

        return true;
    }
}
