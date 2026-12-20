<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\CreateReservationOrderRequest;
use App\Http\Requests\Marketplace\TransitionOrderItemStatusRequest;
use App\Models\OrderDetail;
use App\Models\ReservationOrder;
use App\Services\ReservationOrderService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Gate;

class ReservationOrderController extends Controller
{
    public function __construct(
        private readonly ReservationOrderService $orders,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = ReservationOrder::query()->with(['details.product.farm.farmer']);

        if ($user->isBuyer()) {
            $buyer = $user->buyer()->firstOrFail();
            $query->where('buyer_id', $buyer->buyer_id);
        } elseif (! $user->isAdmin()) {
            throw new AuthorizationException('Buyer or admin role required.');
        }

        $orders = $query->orderByDesc('order_date')->get()->map(fn (ReservationOrder $order): array => [
            ...$order->toArray(),
            'display_totals' => $this->orders->displayOrderTotals($order),
        ]);

        return response()->json([
            'success' => true,
            'data' => $orders,
        ]);
    }

    public function show(Request $request, ReservationOrder $order): JsonResponse
    {
        $user = $request->user();

        if (! $user->isAdmin() && (! $user->isBuyer() || $order->buyer?->user_id !== $user->user_id)) {
            throw new AuthorizationException('Unauthorized access to this reservation order.');
        }

        $order->load(['details.product.farm.farmer']);

        return response()->json([
            'success' => true,
            'data' => [
                ...$order->toArray(),
                'display_totals' => $this->orders->displayOrderTotals($order),
            ],
        ]);
    }

    public function createFromCart(CreateReservationOrderRequest $request): JsonResponse
    {
        Gate::authorize('buyer');

        $buyer = $request->user()->buyer()->firstOrFail();
        $expiresAt = Carbon::parse($request->validated('reservation_expires_at'));

        $order = $this->orders->createFromCart(
            $buyer,
            $expiresAt,
            $request->validated('description'),
            $request->validated('phone'),
        );

        return response()->json([
            'success' => true,
            'data' => [
                ...$order->toArray(),
                'display_totals' => $this->orders->displayOrderTotals($order),
            ],
        ], 201);
    }

    public function farmerOrderDetails(Request $request): JsonResponse
    {
        Gate::authorize('farmer');

        $farmer = $request->user()->farmer()->firstOrFail();

        $details = OrderDetail::query()
            ->with(['reservationOrder.buyer', 'product.farm'])
            ->whereHas('product.farm', fn ($q) => $q->where('farmer_id', $farmer->farmer_id))
            ->orderByDesc('order_detail_id')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $details,
        ]);
    }

    public function transitionItemStatus(TransitionOrderItemStatusRequest $request, OrderDetail $orderDetail): JsonResponse
    {
        $updated = $this->orders->transitionItemStatus(
            $orderDetail,
            $request->validated('item_status'),
            $request->user(),
        );

        return response()->json([
            'success' => true,
            'data' => $updated,
        ]);
    }

    public function cancelOrder(Request $request, ReservationOrder $order): JsonResponse
    {
        Gate::authorize('buyer');

        $cancelled = $this->orders->cancelBuyerOrder($order, $request->user());

        return response()->json([
            'success' => true,
            'data' => [
                ...$cancelled->toArray(),
                'display_totals' => $this->orders->displayOrderTotals($cancelled),
            ],
        ]);
    }
}
