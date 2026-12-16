<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\StoreProductReviewRequest;
use App\Models\Product;
use App\Models\ProductReview;
use App\Models\ReservationOrder;
use App\Services\ProductReviewService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ProductReviewController extends Controller
{
    public function __construct(
        private readonly ProductReviewService $reviews,
    ) {}

    // عرض تقييمات المنتج المعتمد فقط للجمهور العام ومنع كشف المنتجات غير المعتمدة
    public function index(Product $product): JsonResponse
    {
        abort_if($product->publication_status !== 'approved', 404);

        return response()->json([
            'success' => true,
            'data' => $product->reviews()->with('buyer')->orderByDesc('created_at')->get(),
        ]);
    }

    public function store(StoreProductReviewRequest $request, Product $product): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $order = ReservationOrder::query()->findOrFail($request->validated('reservation_order_id'));

        $review = $this->reviews->submitReview(
            $buyer,
            $order,
            $product,
            (int) $request->validated('rating_stars'),
            $request->validated('comment'),
        );

        return response()->json([
            'success' => true,
            'data' => $review->load('buyer'),
        ], 201);
    }

    public function destroy(Request $request, Product $product, ProductReview $review): JsonResponse
    {
        if ($review->product_id !== $product->product_id) {
            abort(404, 'Review does not belong to this product.');
        }

        $user = $request->user();
        $isOwner = $user->isBuyer() && $review->buyer?->user_id === $user->user_id;

        if (! $user->isAdmin() && ! $isOwner) {
            throw new AuthorizationException('Unauthorized to delete this review.');
        }

        $review->delete();

        return response()->json([
            'success' => true,
            'message' => 'Review deleted.',
        ]);
    }
}
