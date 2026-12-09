<?php

namespace App\Services;

use App\Models\Buyer;
use App\Models\OrderDetail;
use App\Models\Product;
use App\Models\ProductReview;
use App\Models\ReservationOrder;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Validation\ValidationException;

class ProductReviewService
{
    public function submitReview(
        Buyer $buyer,
        ReservationOrder $order,
        Product $product,
        int $ratingStars,
        ?string $comment = null,
    ): ProductReview {
        if ($order->buyer_id !== $buyer->buyer_id) {
            throw new AuthorizationException('You can only review products from your own reservation orders.');
        }

        if ($ratingStars < 1 || $ratingStars > 5) {
            throw ValidationException::withMessages([
                'rating_stars' => ['Rating stars must be between 1 and 5.'],
            ]);
        }

        $detail = OrderDetail::query()
            ->where('reservation_order_id', $order->reservation_order_id)
            ->where('product_id', $product->product_id)
            ->first();

        if (! $detail) {
            throw ValidationException::withMessages([
                'product_id' => ['The reviewed product does not belong to the referenced reservation order.'],
            ]);
        }

        if ($detail->item_status !== 'completed') {
            throw ValidationException::withMessages([
                'reservation_order_id' => ['Reviews are only allowed after the order item is completed.'],
            ]);
        }

        $alreadyReviewed = ProductReview::query()
            ->where('reservation_order_id', $order->reservation_order_id)
            ->where('product_id', $product->product_id)
            ->exists();

        if ($alreadyReviewed) {
            throw ValidationException::withMessages([
                'reservation_order_id' => ['This product has already been reviewed for this reservation order.'],
            ]);
        }

        return ProductReview::query()->create([
            'reservation_order_id' => $order->reservation_order_id,
            'product_id' => $product->product_id,
            'buyer_id' => $buyer->buyer_id,
            'rating_stars' => $ratingStars,
            'comment' => $comment,
        ]);
    }
}
