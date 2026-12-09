<?php

namespace App\Services;

use App\Models\Buyer;
use App\Models\Cart;
use App\Models\CartItem;
use App\Models\Product;
use Illuminate\Validation\ValidationException;

class CartService
{
    public function getOrCreateCart(Buyer $buyer): Cart
    {
        return Cart::query()->firstOrCreate([
            'buyer_id' => $buyer->buyer_id,
        ]);
    }

    public function addItem(Buyer $buyer, Product $product, int $scaledQuantity): CartItem
    {
        if ($scaledQuantity <= 0) {
            throw ValidationException::withMessages([
                'quantity' => ['Quantity must be greater than zero.'],
            ]);
        }

        if ($product->publication_status !== 'approved') {
            throw ValidationException::withMessages([
                'product_id' => ['Only approved products can be added to a cart.'],
            ]);
        }

        $cart = $this->getOrCreateCart($buyer);

        $existingItems = $cart->items()->with('product')->get();
        $existingCurrency = $existingItems->first()?->product?->currency;

        if ($existingCurrency !== null && $existingCurrency !== $product->currency) {
            throw ValidationException::withMessages([
                'currency' => ["Cart already contains {$existingCurrency} products. Products with different original currencies ({$product->currency}) cannot be mixed in the same cart."],
            ]);
        }

        $existingItem = $existingItems->firstWhere('product_id', $product->product_id);
        $newQuantity = $existingItem ? ($existingItem->quantity + $scaledQuantity) : $scaledQuantity;

        if ($newQuantity > $product->available_quantity) {
            throw ValidationException::withMessages([
                'quantity' => ['Requested quantity exceeds available product stock.'],
            ]);
        }

        if ($existingItem) {
            $existingItem->quantity = $newQuantity;
            $existingItem->save();

            return $existingItem->refresh();
        }

        return CartItem::query()->create([
            'cart_id' => $cart->cart_id,
            'product_id' => $product->product_id,
            'quantity' => $newQuantity,
        ]);
    }

    public function updateItemQuantity(Buyer $buyer, CartItem $item, int $scaledQuantity): CartItem
    {
        $cart = $this->getOrCreateCart($buyer);

        if ($item->cart_id !== $cart->cart_id) {
            throw ValidationException::withMessages([
                'cart_item_id' => ['Cart item does not belong to this buyer.'],
            ]);
        }

        if ($scaledQuantity <= 0) {
            throw ValidationException::withMessages([
                'quantity' => ['Quantity must be greater than zero.'],
            ]);
        }

        $product = $item->product()->firstOrFail();

        if ($scaledQuantity > $product->available_quantity) {
            throw ValidationException::withMessages([
                'quantity' => ['Requested quantity exceeds available product stock.'],
            ]);
        }

        $item->quantity = $scaledQuantity;
        $item->save();

        return $item->refresh();
    }

    public function removeItem(Buyer $buyer, CartItem $item): void
    {
        $cart = $this->getOrCreateCart($buyer);

        if ($item->cart_id !== $cart->cart_id) {
            throw ValidationException::withMessages([
                'cart_item_id' => ['Cart item does not belong to this buyer.'],
            ]);
        }

        $item->delete();
    }
}
