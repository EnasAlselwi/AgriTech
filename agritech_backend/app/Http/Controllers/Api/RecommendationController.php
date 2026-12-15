<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AgriculturalRecommendation;
use App\Models\AgriculturalRule;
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

        $rulesCount = AgriculturalRule::query()->count();
        $hasCalibratedSoilRules = AgriculturalRule::query()
            ->where('metric_type', 'soil_humidity')
            ->exists();
        $dependencies = [];
        if ($rulesCount === 0) {
            $dependencies[] = 'no_approved_agricultural_rules_configured';
        }
        if (! $hasCalibratedSoilRules) {
            $dependencies[] = 'yl69_raw_adc_requires_site_calibration_before_irrigation_rules';
        }

        return response()->json([
            'success' => true,
            'data' => $recommendations->items(),
            'meta' => [
                'current_page' => $recommendations->currentPage(),
                'last_page' => $recommendations->lastPage(),
                'total' => $recommendations->total(),
                'rules_configured_count' => $rulesCount,
                'has_calibrated_soil_rules' => $hasCalibratedSoilRules,
                'calibration_dependencies' => $dependencies,
            ],
        ]);
    }
}
