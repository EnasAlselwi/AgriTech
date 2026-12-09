<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\AddCartItemRequest;
use App\Http\Requests\Marketplace\UpdateCartItemRequest;
use App\Models\CartItem;
use App\Services\CartService;
use App\Services\ExchangeRateService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class CartController extends Controller
{
    public function __construct(
        private readonly CartService $carts,
        private readonly ExchangeRateService $exchangeRates,
    ) {}

    public function show(Request $request): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $cart = $this->carts->getOrCreateCart($buyer)->load('items.product.farm.farmer');
        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        $items = $cart->items->map(function (CartItem $item) use ($rate): array {
            $product = $item->product;
            $lineTotal = $this->exchangeRates->calculateLineTotalMinor($item->quantity, $product->price);

            return [
                ...$item->toArray(),
                'line_total_minor' => $lineTotal,
                'display_line_totals' => $this->exchangeRates->displayPrices($lineTotal, $product->currency, $rate),
            ];
        });

        return response()->json([
            'success' => true,
            'data' => [
                'cart_id' => $cart->cart_id,
                'buyer_id' => $cart->buyer_id,
                'items' => $items,
            ],
        ]);
    }

    public function addItem(AddCartItemRequest $request): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $product = \App\Models\Product::query()->findOrFail($request->validated('product_id'));

        $item = $this->carts->addItem($buyer, $product, (int) $request->validated('quantity'));

        return response()->json([
            'success' => true,
            'data' => $item->load('product'),
        ], 201);
    }

    public function updateItem(UpdateCartItemRequest $request, CartItem $cartItem): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $item = $this->carts->updateItemQuantity($buyer, $cartItem, (int) $request->validated('quantity'));

        return response()->json([
            'success' => true,
            'data' => $item->load('product'),
        ]);
    }

    public function removeItem(Request $request, CartItem $cartItem): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $this->carts->removeItem($buyer, $cartItem);

        return response()->json([
            'success' => true,
            'message' => 'Item removed from cart.',
        ]);
    }

    public function clear(Request $request): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $cart = $this->carts->getOrCreateCart($buyer);
        $cart->items()->delete();

        return response()->json([
            'success' => true,
            'message' => 'Cart cleared.',
        ]);
    }
}
