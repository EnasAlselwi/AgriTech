<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AgriculturalRecommendation;
use App\Models\Farm;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class RecommendationController extends Controller
{
    public function indexByFarm(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        $recommendations = AgriculturalRecommendation::query()
            ->with(['rule', 'reading.sensor.field'])
            ->whereHas('reading.sensor.field', fn ($q) => $q->where('farm_id', $farm->farm_id))
            ->orderByDesc('recommended_at')
            ->paginate(50);

        return response()->json([
            'success' => true,
            'data' => $recommendations->items(),
            'meta' => [
                'current_page' => $recommendations->currentPage(),
                'last_page' => $recommendations->lastPage(),
                'total' => $recommendations->total(),
            ],
        ]);
    }
}
