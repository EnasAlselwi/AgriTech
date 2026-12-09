<?php

namespace App\Contracts\Firebase;

interface FirebaseStorageInterface
{
    /**
     * Upload a public product image to Firebase Storage (products/{product_id}/{filename}).
     *
     * @return array{object_path: string, url: string, visibility: string}
     */
    public function uploadProductImage(string $localPath, int $productId, string $filename, string $contentType = 'image/jpeg'): array;

    /**
     * Upload a private plant diagnosis image to Firebase Storage (diagnoses/{farm_id}/{filename}).
     *
     * @return array{object_path: string, url: string, visibility: string}
     */
    public function uploadDiagnosisImage(string $localPath, int $farmId, string $filename, string $contentType = 'image/jpeg'): array;

    public function deleteObject(string $objectPath): bool;
}
