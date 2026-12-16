<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Agriculture\StoreAgriculturalRuleRequest;
use App\Http\Requests\Agriculture\UpdateAgriculturalRuleRequest;
use App\Models\AgriculturalRule;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class AgriculturalRuleController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => AgriculturalRule::query()->orderBy('rule_id')->get(),
        ]);
    }

    public function store(StoreAgriculturalRuleRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $rule = AgriculturalRule::query()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $rule,
        ], 201);
    }

    public function update(UpdateAgriculturalRuleRequest $request, AgriculturalRule $rule): JsonResponse
    {
        Gate::authorize('admin');

        $rule->fill($request->validated());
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
