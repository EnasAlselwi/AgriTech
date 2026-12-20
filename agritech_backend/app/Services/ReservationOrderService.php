<?php

namespace App\Services;

use App\Jobs\SendFcmNotificationJob;
use App\Models\Buyer;
use App\Models\Cart;
use App\Models\Notification;
use App\Models\OrderDetail;
use App\Models\Product;
use App\Models\ReservationOrder;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;

class ReservationOrderService
{
    public function __construct(
        private readonly ExchangeRateService $exchangeRates,
    ) {}

    public function createFromCart(
        Buyer $buyer,
        Carbon $reservationExpiresAt,
        ?string $description = null,
        ?string $checkoutPhone = null,
    ): ReservationOrder {
        return DB::transaction(function () use ($buyer, $reservationExpiresAt, $description, $checkoutPhone): ReservationOrder {
            /** @var User $buyerUser */
            $buyerUser = User::query()->findOrFail($buyer->user_id);
            $hasSavedPhone = is_string($buyerUser->phone) && trim($buyerUser->phone) !== '';

            if (! $hasSavedPhone) {
                $normalizedPhone = is_string($checkoutPhone)
                    ? preg_replace('/[\s\-]+/', '', trim($checkoutPhone))
                    : '';

                if ($normalizedPhone === '' || $normalizedPhone === null) {
                    throw ValidationException::withMessages([
                        'phone' => ['A valid phone number is required to complete your reservation order.'],
                    ]);
                }

                $phoneTaken = User::query()
                    ->where('phone', $normalizedPhone)
                    ->where('user_id', '!=', $buyerUser->user_id)
                    ->exists();

                if ($phoneTaken) {
                    throw ValidationException::withMessages([
                        'phone' => ['This phone number is already associated with another account.'],
                    ]);
                }

                $buyerUser->phone = $normalizedPhone;
                $buyerUser->save();
            }

            $cart = Cart::query()->where('buyer_id', $buyer->buyer_id)->first();

            if (! $cart) {
                throw ValidationException::withMessages([
                    'cart' => ['Cart is empty.'],
                ]);
            }

            $cartItems = $cart->items()->with('product.farm.farmer')->get();

            if ($cartItems->isEmpty()) {
                throw ValidationException::withMessages([
                    'cart' => ['Cart is empty.'],
                ]);
            }

            $currencies = $cartItems->pluck('product.currency')->unique()->values();

            if ($currencies->count() !== 1) {
                throw ValidationException::withMessages([
                    'currency' => ['Reservation order must contain products in one original currency only.'],
                ]);
            }

            $currency = (string) $currencies->first();
            $this->exchangeRates->assertSupportedCurrency($currency);

            $orderDate = Carbon::now();

            if ($reservationExpiresAt->lte($orderDate)) {
                throw ValidationException::withMessages([
                    'reservation_expires_at' => ['Reservation expiration must be after the order date.'],
                ]);
            }

            $rateSnapshot = $this->exchangeRates->getCurrentRate();
            $totalPrice = 0;

            foreach ($cartItems as $item) {
                $product = $item->product;

                if (! $product || $product->publication_status !== 'approved') {
                    throw ValidationException::withMessages([
                        'product_id' => ['All products in the cart must be approved before creating a reservation order.'],
                    ]);
                }

                if ($item->quantity > $product->available_quantity) {
                    throw ValidationException::withMessages([
                        'quantity' => ["Insufficient available stock for product '{$product->product_name}'."],
                    ]);
                }

                $totalPrice += $this->exchangeRates->calculateLineTotalMinor($item->quantity, $product->price);
            }

            $order = ReservationOrder::query()->create([
                'buyer_id' => $buyer->buyer_id,
                'currency' => $currency,
                'total_price' => $totalPrice,
                'exchange_rate_usd_to_yer' => $rateSnapshot['rate_scaled'],
                'exchange_rate_effective_at' => $rateSnapshot['effective_at']->toDateTimeString(),
                'order_date' => $orderDate->toDateTimeString(),
                'reservation_expires_at' => $reservationExpiresAt->toDateTimeString(),
                'order_status' => 'pending',
            ]);

            $farmerUserIds = [];

            foreach ($cartItems as $item) {
                $product = $item->product;

                OrderDetail::query()->create([
                    'reservation_order_id' => $order->reservation_order_id,
                    'product_id' => $product->product_id,
                    'requested_quantity' => $item->quantity,
                    'unit_price' => $product->price,
                    'item_status' => 'pending',
                    'description' => $description,
                ]);

                $farmerUserId = $product->farm?->farmer?->user_id;
                if ($farmerUserId !== null) {
                    $farmerUserIds[$farmerUserId] = $farmerUserId;
                }
            }

            // Clear converted cart items while keeping the persistent cart row
            $cart->items()->delete();

            // Notify buyer and each distinct farmer
            $createdNotifications = [];
            $createdNotifications[] = Notification::query()->create([
                'user_id' => $buyer->user_id,
                'reservation_order_id' => $order->reservation_order_id,
                'title' => 'Reservation order created',
                'message' => "Your reservation order #{$order->reservation_order_id} has been submitted.",
                'notification_type' => 'reservation_order',
                'read_status' => 'unread',
                'notification_timestamp' => $orderDate->toDateTimeString(),
                'reference_id' => $order->reservation_order_id,
            ]);

            foreach ($farmerUserIds as $farmerUserId) {
                $createdNotifications[] = Notification::query()->create([
                    'user_id' => $farmerUserId,
                    'reservation_order_id' => $order->reservation_order_id,
                    'title' => 'New reservation request',
                    'message' => "You have new product items in reservation order #{$order->reservation_order_id}.",
                    'notification_type' => 'reservation_order',
                    'read_status' => 'unread',
                    'notification_timestamp' => $orderDate->toDateTimeString(),
                    'reference_id' => $order->reservation_order_id,
                ]);
            }

            DB::afterCommit(static function () use ($createdNotifications): void {
                foreach ($createdNotifications as $n) {
                    SendFcmNotificationJob::dispatch($n->notification_id);
                }
            });

            return $order->load('details.product.farm.farmer');
        });
    }

    public function transitionItemStatus(
        OrderDetail $detail,
        string $newStatus,
        ?User $actor = null,
        bool $isExpiryJob = false,
    ): OrderDetail {
        $allowedStatuses = ['pending', 'confirmed', 'completed', 'cancelled', 'expired'];
        if (! in_array($newStatus, $allowedStatuses, true)) {
            throw new InvalidArgumentException("Invalid item status '{$newStatus}'.");
        }

        return DB::transaction(function () use ($detail, $newStatus, $actor, $isExpiryJob): OrderDetail {
            $detail = OrderDetail::query()
                ->with(['reservationOrder.buyer', 'product.farm.farmer'])
                ->findOrFail($detail->order_detail_id);

            $currentStatus = $detail->item_status;

            if ($currentStatus === $newStatus) {
                return $detail;
            }

            $this->authorizeTransition($detail, $currentStatus, $newStatus, $actor, $isExpiryJob);

            /** @var Product $product */
            $product = Product::query()->findOrFail($detail->product_id);

            // Stock decreases ONLY when pending -> confirmed
            if ($currentStatus === 'pending' && $newStatus === 'confirmed') {
                if ($product->available_quantity < $detail->requested_quantity) {
                    throw ValidationException::withMessages([
                        'quantity' => ['Insufficient available stock to confirm this reservation item.'],
                    ]);
                }

                $product->available_quantity -= $detail->requested_quantity;
                $product->save();
            }

            // Stock restores ONLY when confirmed -> cancelled or confirmed -> expired
            if ($currentStatus === 'confirmed' && in_array($newStatus, ['cancelled', 'expired'], true)) {
                $product->available_quantity += $detail->requested_quantity;
                $product->save();
            }

            $detail->item_status = $newStatus;
            $detail->save();

            // Recompute header status inside the same transaction
            $order = $detail->reservationOrder;
            $itemStatuses = $order->details()->pluck('item_status')->all();
            $order->order_status = self::deriveHeaderStatus($itemStatuses);
            $order->save();

            // Notify buyer (and farmer if buyer cancelled)
            $productName = $detail->product?->product_name ?? "#{$detail->product_id}";
            $buyerUserId = $order->buyer?->user_id;
            $farmerUserId = $detail->product?->farm?->farmer?->user_id;
            $statusNotifs = [];

            if ($buyerUserId !== null) {
                $statusNotifs[] = Notification::query()->create([
                    'user_id' => $buyerUserId,
                    'reservation_order_id' => $order->reservation_order_id,
                    'title' => 'تحديث حالة الحجز',
                    'message' => "تم تحديث حالة المنتج '{$productName}' في الطلب #{$order->reservation_order_id} إلى '{$newStatus}'.",
                    'notification_type' => 'reservation_order',
                    'read_status' => 'unread',
                    'notification_timestamp' => Carbon::now()->toDateTimeString(),
                    'reference_id' => $order->reservation_order_id,
                ]);
            }

            if ($newStatus === 'cancelled' && $farmerUserId !== null && $actor?->user_id !== $farmerUserId) {
                $statusNotifs[] = Notification::query()->create([
                    'user_id' => $farmerUserId,
                    'reservation_order_id' => $order->reservation_order_id,
                    'title' => 'إلغاء حجز منتج',
                    'message' => "تم إلغاء حجز '{$productName}' في الطلب #{$order->reservation_order_id}.",
                    'notification_type' => 'reservation_order',
                    'read_status' => 'unread',
                    'notification_timestamp' => Carbon::now()->toDateTimeString(),
                    'reference_id' => $order->reservation_order_id,
                ]);
            }

            if ($statusNotifs !== []) {
                DB::afterCommit(static function () use ($statusNotifs): void {
                    foreach ($statusNotifs as $n) {
                        SendFcmNotificationJob::dispatch($n->notification_id);
                    }
                });
            }

            return $detail->refresh()->load('reservationOrder', 'product');
        });
    }

    public function cancelBuyerOrder(ReservationOrder $order, User $actor): ReservationOrder
    {
        return DB::transaction(function () use ($order, $actor): ReservationOrder {
            $order = ReservationOrder::query()->with('details')->findOrFail($order->reservation_order_id);
            $buyer = $order->buyer;
            if (! $buyer || $buyer->user_id !== $actor->user_id) {
                throw new AuthorizationException('Only the owning buyer may cancel this order.');
            }

            foreach ($order->details as $detail) {
                if (in_array($detail->item_status, ['pending', 'confirmed'], true)) {
                    $this->transitionItemStatus($detail, 'cancelled', $actor);
                }
            }

            return $order->refresh()->load('details.product');
        });
    }

    /**
     * Deterministic 7-rule overall order status derivation from item statuses.
     *
     * @param  array<int, string>  $itemStatuses
     */
    public static function deriveHeaderStatus(array $itemStatuses): string
    {
        if ($itemStatuses === []) {
            throw new InvalidArgumentException('Cannot derive order status for an order with no items.');
        }

        $hasPending = in_array('pending', $itemStatuses, true);
        $hasConfirmed = in_array('confirmed', $itemStatuses, true);
        $hasCompleted = in_array('completed', $itemStatuses, true);
        $hasExpired = in_array('expired', $itemStatuses, true);

        // Rules 1, 2, 3, 4: Any open item (pending or confirmed)
        if ($hasPending || $hasConfirmed) {
            return ($hasConfirmed || $hasCompleted) ? 'confirmed' : 'pending';
        }

        // Rule 5: No pending or confirmed, and at least one completed
        if ($hasCompleted) {
            return 'completed';
        }

        // Rule 7 vs Rule 6: All terminal (cancelled / expired), zero completed
        return $hasExpired ? 'expired' : 'cancelled';
    }

    /**
     * Expire all overdue eligible (pending or confirmed) order items transactionally and idempotently.
     *
     * @return array{expired_items: int, affected_orders: int, stock_restored_items: int}
     */
    public function expireOverdueItems(?Carbon $asOf = null): array
    {
        $cutoff = ($asOf ?? Carbon::now())->toDateTimeString();

        $candidateIds = OrderDetail::query()
            ->whereIn('item_status', ['pending', 'confirmed'])
            ->whereHas('reservationOrder', fn ($q) => $q->where('reservation_expires_at', '<=', $cutoff))
            ->orderBy('order_detail_id')
            ->pluck('order_detail_id');

        $expiredItems = 0;
        $stockRestoredItems = 0;
        $affectedOrderIds = [];

        foreach ($candidateIds as $detailId) {
            DB::transaction(function () use ($detailId, $cutoff, &$expiredItems, &$stockRestoredItems, &$affectedOrderIds): void {
                $detail = OrderDetail::query()
                    ->with('reservationOrder')
                    ->find($detailId);

                if (! $detail || ! in_array($detail->item_status, ['pending', 'confirmed'], true)) {
                    return;
                }

                $order = $detail->reservationOrder;
                if (! $order || $order->reservation_expires_at->toDateTimeString() > $cutoff) {
                    return;
                }

                $wasConfirmed = $detail->item_status === 'confirmed';

                $this->transitionItemStatus($detail, 'expired', null, true);

                $expiredItems++;
                if ($wasConfirmed) {
                    $stockRestoredItems++;
                }
                $affectedOrderIds[$order->reservation_order_id] = true;
            });
        }

        return [
            'expired_items' => $expiredItems,
            'affected_orders' => count($affectedOrderIds),
            'stock_restored_items' => $stockRestoredItems,
        ];
    }

    /**
     * Display historical order totals using ONLY the order's snapshotted exchange rate.
     *
     * @return array{original_currency: string, original_amount_minor: int, usd_minor: int, yer_minor: int, exchange_rate_usd_to_yer: int}
     */
    public function displayOrderTotals(ReservationOrder $order): array
    {
        return $this->exchangeRates->displayPrices(
            $order->total_price,
            $order->currency,
            $order->exchange_rate_usd_to_yer,
        );
    }

    private function authorizeTransition(
        OrderDetail $detail,
        string $currentStatus,
        string $newStatus,
        ?User $actor,
        bool $isExpiryJob,
    ): void {
        if ($isExpiryJob) {
            if (! in_array($currentStatus, ['pending', 'confirmed'], true) || $newStatus !== 'expired') {
                throw new AuthorizationException('Expiry job may only expire pending or confirmed items.');
            }

            return;
        }

        if (! $actor) {
            throw new AuthorizationException('An authenticated actor is required for status transitions.');
        }

        if ($actor->isAdmin()) {
            return;
        }

        $ownerFarmerUserId = $detail->product?->farm?->farmer?->user_id;
        $orderBuyerUserId = $detail->reservationOrder?->buyer?->user_id;

        if ($actor->isFarmer()) {
            if ($ownerFarmerUserId !== $actor->user_id) {
                throw new AuthorizationException('Farmers may only update their own order items.');
            }

            $validFarmerTransition = match ($currentStatus) {
                'pending' => in_array($newStatus, ['confirmed', 'cancelled'], true),
                'confirmed' => in_array($newStatus, ['completed', 'cancelled'], true),
                default => false,
            };

            if (! $validFarmerTransition) {
                throw new AuthorizationException("Farmer cannot transition item from '{$currentStatus}' to '{$newStatus}'.");
            }

            return;
        }

        if ($actor->isBuyer()) {
            if ($orderBuyerUserId !== $actor->user_id) {
                throw new AuthorizationException('Buyers may only cancel their own reservation items.');
            }

            if ($newStatus !== 'cancelled' || ! in_array($currentStatus, ['pending', 'confirmed'], true)) {
                throw new AuthorizationException('Buyers may only cancel pending or confirmed items.');
            }

            return;
        }

        throw new AuthorizationException('Unauthorized status transition.');
    }
}
