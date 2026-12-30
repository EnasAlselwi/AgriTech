<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AgriculturalRecommendation;
use App\Models\Farm;
use App\Models\SensorReading;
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
            ->orderByDesc('recommendation_id')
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

    public function indexByReading(SensorReading $reading): JsonResponse
    {
        $farm = $reading->sensor?->field?->farm;
        if (! $farm) {
            abort(404);
        }

        Gate::authorize('view', $farm);

        $recommendations = AgriculturalRecommendation::query()
            ->with(['rule', 'reading.sensor.field'])
            ->where('reading_id', $reading->reading_id)
            ->orderByDesc('recommendation_id')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $recommendations,
        ]);
    }

    public function complete(AgriculturalRecommendation $recommendation): JsonResponse
    {
        $farm = $recommendation->reading?->sensor?->field?->farm;
        if (! $farm) {
            abort(404);
        }

        Gate::authorize('view', $farm);

        $recommendation->is_completed = true;
        $recommendation->completed_at = now();
        $recommendation->save();

        return response()->json([
            'success' => true,
            'data' => $recommendation->refresh(),
        ]);
    }
}
