<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Farm\StoreFieldRequest;
use App\Http\Requests\Farm\UpdateFieldRequest;
use App\Models\Farm;
use App\Models\Field;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Gate;

class FieldController extends Controller
{
    public function index(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->fields()->orderBy('field_id')->get(),
        ]);
    }

    public function store(StoreFieldRequest $request, Farm $farm): JsonResponse
    {
        Gate::authorize('update', $farm);

        $field = $farm->fields()->create($request->validated());

        return response()->json([
            'success' => true,
            'data' => $field,
        ], 201);
    }

    public function show(Field $field): JsonResponse
    {
        Gate::authorize('view', $field);

        return response()->json([
            'success' => true,
            'data' => $field->load('sensors'),
        ]);
    }

    public function update(UpdateFieldRequest $request, Field $field): JsonResponse
    {
        Gate::authorize('update', $field);

        $field->fill($request->validated());
        $field->save();

        return response()->json([
            'success' => true,
            'data' => $field->refresh(),
        ]);
    }

    public function destroy(Field $field): JsonResponse
    {
        Gate::authorize('delete', $field);

        if ($field->sensors()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete field with linked sensors.',
            ], 409);
        }

        $field->delete();

        return response()->json([
            'success' => true,
            'message' => 'Field deleted.',
        ]);
    }
}
