<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\StoreProductImageRequest;
use App\Models\Product;
use App\Models\ProductImage;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ProductImageController extends Controller
{
    public function store(StoreProductImageRequest $request, Product $product): JsonResponse
    {
        Gate::authorize('update', $product);

        $data = $request->validated();
        $isPrimary = (bool) ($data['is_primary'] ?? false);

        $image = DB::transaction(function () use ($product, $data, $isPrimary): ProductImage {
            if ($isPrimary) {
                $product->images()->where('is_primary', 1)->update(['is_primary' => 0]);
            }

            return $product->images()->create([
                'image_url' => $data['image_url'],
                'is_primary' => $isPrimary,
            ]);
        });

        return response()->json([
            'success' => true,
            'data' => $image,
        ], 201);
    }

    public function destroy(Product $product, ProductImage $image): JsonResponse
    {
        Gate::authorize('update', $product);

        if ($image->product_id !== $product->product_id) {
            abort(404, 'Image does not belong to this product.');
        }

        $image->delete();

        return response()->json([
            'success' => true,
            'message' => 'Product image deleted.',
        ]);
    }
}
