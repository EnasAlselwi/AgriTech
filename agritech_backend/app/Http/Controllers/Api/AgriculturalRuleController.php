<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreAgriculturalRuleRequest;
use App\Http\Requests\Agriculture\UpdateAgriculturalRuleRequest;
use App\Models\AgriculturalRule;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

use Illuminate\Http\Request;

class AgriculturalRuleController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = AgriculturalRule::query()->orderBy('priority')->orderBy('rule_id');

        $cropType = trim((string) $request->query('crop_type', ''));
        if ($cropType !== '') {
            $query->where('crop_type', 'like', "%{$cropType}%");
        }

        $region = trim((string) $request->query('region', ''));
        if ($region !== '') {
            $query->where('region_scope', 'like', "%{$region}%");
        }

        if ($request->boolean('executable_only')) {
            $query->where('is_active', true)->where('validation_status', 'approved');
        }

        $rules = $query->get();

        return response()->json([
            'success' => true,
            'data' => $rules,
            'meta' => [
                'total' => $rules->count(),
                'executable_count' => $rules->filter(
                    fn (AgriculturalRule $r) => $r->is_active && $r->validation_status === 'approved'
                )->count(),
            ],
        ]);
    }

    public function store(StoreAgriculturalRuleRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $validated = $request->validated();
        $validated['validation_status'] = $validated['validation_status'] ?? 'needs_review';
        $validated['is_active'] = ($validated['validation_status'] === 'approved')
            ? (bool) ($validated['is_active'] ?? false)
            : false;

        $rule = AgriculturalRule::query()->create($validated);

        return response()->json([
            'success' => true,
            'data' => $rule,
        ], 201);
    }

    public function update(UpdateAgriculturalRuleRequest $request, AgriculturalRule $rule): JsonResponse
    {
        Gate::authorize('admin');

        $validated = $request->validated();
        $rule->fill($validated);
        if ($rule->validation_status !== 'approved') {
            $rule->is_active = false;
        }
        $rule->save();

        return response()->json([
            'success' => true,
            'data' => $rule->refresh(),
        ]);
    }

    public function destroy(AgriculturalRule $rule): JsonResponse
    {
        Gate::authorize('admin');

        $rule->delete();

        return response()->json([
            'success' => true,
            'message' => 'Agricultural rule deleted.',
        ]);
    }
}
