<?php

namespace App\Services;

use App\Models\Disease;

class DiseaseLabelResolver
{
    public const VALID_LABELS = [
        'Fungal_Disease',
        'Healthy',
        'Miner',
        'Phoma',
    ];

    /**
     * Resolve authoritative DB disease_id from the AI model's predicted_label.
     * Returns null when predicted_label is 'Healthy'.
     */
    public function resolveDiseaseId(?string $predictedLabel): ?int
    {
        if ($predictedLabel === null || $predictedLabel === '' || $predictedLabel === 'Healthy') {
            return null;
        }

        $id = Disease::query()
            ->where('name_en', $predictedLabel)
            ->value('disease_id');

        return $id !== null ? (int) $id : null;
    }
}
