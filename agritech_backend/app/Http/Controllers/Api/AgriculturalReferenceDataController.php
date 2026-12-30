<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AgriculturalReferenceData;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AgriculturalReferenceDataController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = AgriculturalReferenceData::query()->orderBy('reference_data_id');

        foreach (['source_code', 'metric_code', 'cultivar', 'governorate', 'district'] as $field) {
            $value = trim((string) $request->query($field, ''));
            if ($value !== '') {
                $query->where($field, 'like', "%{$value}%");
            }
        }

        $items = $query->get();

        return response()->json([
            'success' => true,
            'data' => $items,
            'meta' => [
                'total' => $items->count(),
                'note' => 'Published observations and guidelines only — not executable thresholds.',
            ],
        ]);
    }
}
