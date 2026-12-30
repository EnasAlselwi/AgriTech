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
     * Centralized normalized aliases for each authoritative AI model class.
     * Keys are canonical model labels; values are lowercase normalized aliases
     * (underscores/hyphens collapsed to single spaces) matched against DB columns.
     *
     * @var array<string, list<string>>
     */
    private const LABEL_ALIASES = [
        'Fungal_Disease' => [
            'fungal disease',
            'fungaldisease',
            'coffee leaf rust',
            'hemileia vastatrix',
            'cercospora',
            'cercospora coffeicola',
            'أمراض فطرية',
            'صدأ أوراق البن',
            'مرض فطري',
        ],
        'Healthy' => [
            'healthy',
            'healthy leaf',
            'ورقة سليمة',
            'أوراق سليمة',
            'سليم',
        ],
        'Miner' => [
            'miner',
            'leaf miner',
            'coffee leaf miner',
            'leucoptera coffeella',
            'حفار أوراق البن',
            'حافرة الأنفاق',
            'حفارة أوراق البن',
        ],
        'Phoma' => [
            'phoma',
            'phoma blight',
            'phoma costarricensis',
            'تبقع الفوما',
            'اللفحة الفومية',
            'لفحة الفوما',
        ],
    ];

    /**
     * Normalize a disease label or name for case/separator-insensitive matching.
     */
    public function normalize(?string $value): string
    {
        if ($value === null) {
            return '';
        }

        $trimmed = mb_strtolower(trim($value), 'UTF-8');
        if ($trimmed === '') {
            return '';
        }

        $replaced = preg_replace('/[_\-]+/u', ' ', $trimmed) ?? $trimmed;
        $collapsed = preg_replace('/\s+/u', ' ', $replaced) ?? $replaced;

        return trim($collapsed);
    }

    /**
     * Resolve the canonical AI model class label from a raw input or alias.
     */
    public function canonicalLabel(?string $rawLabel): ?string
    {
        $normalized = $this->normalize($rawLabel);
        if ($normalized === '') {
            return null;
        }

        foreach (self::VALID_LABELS as $label) {
            if ($this->normalize($label) === $normalized) {
                return $label;
            }
        }

        foreach (self::LABEL_ALIASES as $canonical => $aliases) {
            foreach ($aliases as $alias) {
                if ($this->normalize($alias) === $normalized) {
                    return $canonical;
                }
            }
        }

        return null;
    }

    /**
     * Resolve authoritative DB disease_id from the AI model's predicted_label.
     * Returns null when predicted_label is empty or resolves to 'Healthy'.
     */
    public function resolveDiseaseId(?string $predictedLabel): ?int
    {
        if ($predictedLabel === null || trim($predictedLabel) === '') {
            return null;
        }

        $canonical = $this->canonicalLabel($predictedLabel);
        if ($canonical === 'Healthy') {
            return null;
        }

        $exactTarget = $canonical ?? trim($predictedLabel);

        $exactId = Disease::query()
            ->where('name_en', $exactTarget)
            ->value('disease_id');

        if ($exactId !== null) {
            return (int) $exactId;
        }

        // Fallback: case- and separator-insensitive match against known aliases and DB fields.
        $candidates = [$this->normalize($exactTarget)];
        if ($canonical !== null) {
            foreach (self::LABEL_ALIASES[$canonical] ?? [] as $alias) {
                $candidates[] = $this->normalize($alias);
            }
        }
        $candidates = array_values(array_unique(array_filter($candidates)));

        $diseases = Disease::query()
            ->select(['disease_id', 'name_en', 'name_ar', 'scientific_name'])
            ->orderBy('disease_id')
            ->get();

        foreach ($diseases as $disease) {
            $nameEn = $this->normalize($disease->name_en);
            $nameAr = $this->normalize($disease->name_ar);
            $sciName = $this->normalize($disease->scientific_name);

            foreach ($candidates as $candidate) {
                if ($candidate === $nameEn || $candidate === $nameAr) {
                    return (int) $disease->disease_id;
                }
                if ($sciName !== '' && ($candidate === $sciName || str_contains($sciName, $candidate))) {
                    return (int) $disease->disease_id;
                }
                if ($nameAr !== '' && $candidate !== '' && str_contains($nameAr, $candidate)) {
                    return (int) $disease->disease_id;
                }
            }
        }

        return null;
    }
}
