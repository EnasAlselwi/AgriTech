<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\StoreProductImageRequest;
use App\Models\Product;
use App\Models\ProductImage;
use App\Services\LocalImageStorageService;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ProductImageController extends Controller
{
    public function __construct(
        private readonly LocalImageStorageService $imageStorage,
    ) {}

    public function store(StoreProductImageRequest $request, Product $product): JsonResponse
    {
        Gate::authorize('update', $product);

        $data = $request->validated();
        $isPrimary = (bool) ($data['is_primary'] ?? false);

        $imageUrl = $request->hasFile('image')
            ? $this->imageStorage->storePublicProductImage($request->file('image'))
            : (string) $data['image_url'];

        $image = DB::transaction(function () use ($product, $imageUrl, $isPrimary): ProductImage {
            if ($isPrimary) {
                $product->images()->where('is_primary', 1)->update(['is_primary' => 0]);
            }

            return $product->images()->create([
                'image_url' => $imageUrl,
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

        $oldUrl = $image->image_url;
        $image->delete();
        $this->imageStorage->deletePublicByUrl($oldUrl);

        return response()->json([
            'success' => true,
            'message' => 'Product image deleted.',
        ]);
    }
}
