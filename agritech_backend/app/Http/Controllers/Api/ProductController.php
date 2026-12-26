<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\ModerateProductRequest;
use App\Http\Requests\Marketplace\StoreProductRequest;
use App\Http\Requests\Marketplace\UpdateProductRequest;
use App\Models\Farm;
use App\Models\Product;
use App\Models\User;
use App\Services\ExchangeRateService;
use App\Services\NotificationDispatchService;
use App\Services\ProductImageService;
use App\Services\ProductModerationService;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ProductController extends Controller
{
    public function __construct(
        private readonly ExchangeRateService $exchangeRates,
        private readonly ProductModerationService $moderation,
        private readonly NotificationDispatchService $notifications,
    ) {}

    public function indexPublic(Request $request): JsonResponse
    {
        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        $query = Product::approved()
            ->with(['farm.farmer', 'images'])
            ->withAvg('reviews', 'rating_stars')
            ->withCount('reviews');

        if ($search = trim((string) $request->query('search', ''))) {
            $query->where(function ($q) use ($search): void {
                $q->where('product_name', 'like', "%{$search}%")
                    ->orWhere('description', 'like', "%{$search}%")
                    ->orWhere('agricultural_region', 'like', "%{$search}%");
            });
        }
        if ($currency = $request->query('currency')) {
            $query->where('currency', strtoupper((string) $currency));
        }
        if ($region = $request->query('governorate', $request->query('agricultural_region'))) {
            $query->where('agricultural_region', 'like', '%'.trim((string) $region).'%');
        }
        if ($processing = $request->query('processing_method')) {
            $query->where('processing_method', (string) $processing);
        }
        if ($request->filled('min_price')) {
            $query->where('price', '>=', (int) $request->query('min_price'));
        }
        if ($request->filled('max_price')) {
            $query->where('price', '<=', (int) $request->query('max_price'));
        }
        if ($request->boolean('in_stock')) {
            $query->where('available_quantity', '>', 0);
        }

        match ((string) $request->query('sort', 'newest')) {
            'price_asc' => $query->orderBy('price'),
            'price_desc' => $query->orderByDesc('price'),
            default => $query->orderByDesc('published_at'),
        };

        $perPage = max(1, min(100, (int) $request->query('per_page', 20)));
        $paginated = $query->paginate($perPage);

        $items = collect($paginated->items())->map(function (Product $p) use ($rate): array {
            $formatted = $this->formatProduct($p, $rate);
            $formatted['avg_rating'] = $p->reviews_avg_rating_stars !== null
                ? round((float) $p->reviews_avg_rating_stars, 2)
                : null;
            $formatted['reviews_count'] = (int) ($p->reviews_count ?? 0);

            return $formatted;
        });

        return response()->json([
            'success' => true,
            'data' => $items,
            'meta' => [
                'current_page' => $paginated->currentPage(),
                'last_page' => $paginated->lastPage(),
                'per_page' => $paginated->perPage(),
                'total' => $paginated->total(),
            ],
        ]);
    }

    public function showPublic(Product $product): JsonResponse
    {
        if ($product->publication_status !== 'approved') {
            abort(404, 'Product not found.');
        }

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'data' => $this->formatProduct($product->load(['farm.farmer', 'images', 'reviews']), $rate),
        ]);
    }

    public function indexAdmin(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        $query = Product::query()->with(['farm.farmer', 'images']);

        $status = $request->query('publication_status');
        if (is_string($status) && in_array($status, ['pending', 'approved', 'rejected', 'suspended'], true)) {
            $query->where('publication_status', $status);
        }

        $search = $request->query('search');
        if (is_string($search) && trim($search) !== '') {
            $term = '%'.trim($search).'%';
            $query->where(function ($q) use ($term): void {
                $q->where('product_name', 'like', $term)
                    ->orWhere('agricultural_region', 'like', $term);
            });
        }

        $products = $query
            ->orderByDesc('product_id')
            ->get()
            ->map(fn (Product $p): array => $this->formatProduct($p, $rate));

        return response()->json([
            'success' => true,
            'data' => $products,
        ]);
    }

    public function indexFarmer(Request $request): JsonResponse
    {
        Gate::authorize('farmer');

        $farmer = $request->user()->farmer()->firstOrFail();
        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        $products = Product::query()
            ->whereHas('farm', fn ($q) => $q->where('farmer_id', $farmer->farmer_id))
            ->with(['farm', 'images'])
            ->orderByDesc('product_id')
            ->get()
            ->map(fn (Product $p): array => $this->formatProduct($p, $rate));

        return response()->json([
            'success' => true,
            'data' => $products,
        ]);
    }

    public function store(StoreProductRequest $request): JsonResponse
    {
        Gate::authorize('create', Product::class);

        $data = $request->validated();
        $farm = Farm::query()->findOrFail($data['farm_id']);
        Gate::authorize('update', $farm);

        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = Product::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingProductResponse($existing, (int) $farm->farm_id, $data);
            }
        }

        try {
            $product = Product::query()->create([
                ...$data,
                'publication_status' => 'pending',
                'published_at' => null,
            ]);
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = Product::query()->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingProductResponse($existing, (int) $farm->farm_id, $data);
                }
            }
            throw $e;
        }

        $this->notifyAdminsNewPendingProduct($product, $request->user());

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $this->formatProduct($product->load(['farm', 'images']), $rate),
        ], 201);
    }

    private function notifyAdminsNewPendingProduct(Product $product, ?User $creator): void
    {
        $admins = User::query()
            ->where('role', 'admin')
            ->where('account_status', 'active')
            ->where('notifications_enabled', true)
            ->get();

        foreach ($admins as $admin) {
            if ($creator !== null && (int) $admin->user_id === (int) $creator->user_id) {
                continue;
            }
            $isAr = ($admin->preferred_language ?? 'ar') !== 'en';
            $title = $isAr ? 'منتج جديد بانتظار المراجعة' : 'New Product Awaiting Review';
            $message = $isAr
                ? "تمت إضافة المنتج '{$product->product_name}' وهو بانتظار مراجعتك."
                : "Product '{$product->product_name}' was submitted and is awaiting review.";

            $this->notifications->notifyUser(
                userId: (int) $admin->user_id,
                title: $title,
                message: $message,
                notificationType: 'system',
                referenceId: (int) $product->product_id,
            );
        }
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingProductResponse(Product $existing, int $farmId, array $data): JsonResponse
    {
        if ((int) $existing->farm_id !== $farmId) {
            return $this->idempotencyConflictResponse('product');
        }

        $matches = (string) $existing->product_name === (string) ($data['product_name'] ?? '')
            && (string) ($existing->description ?? '') === (string) ($data['description'] ?? '')
            && (int) $existing->price === (int) ($data['price'] ?? -1)
            && (string) $existing->currency === (string) ($data['currency'] ?? '')
            && (int) $existing->available_quantity === (int) ($data['available_quantity'] ?? -1)
            && (string) $existing->unit_of_measure === (string) ($data['unit_of_measure'] ?? '');

        if (! $matches) {
            return $this->idempotencyConflictResponse('product');
        }

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'deduplicated' => true,
            'data' => $this->formatProduct($existing->load(['farm', 'images']), $rate),
        ]);
    }

    private function idempotencyConflictResponse(string $resource): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => "Conflict: client_event_id has already been used with a different {$resource} payload.",
            'error_code' => 'IDEMPOTENCY_PAYLOAD_CONFLICT',
        ], 409);
    }

    public function update(UpdateProductRequest $request, Product $product): JsonResponse
    {
        Gate::authorize('update', $product);

        $product->fill($request->validated());
        $product->save();

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'data' => $this->formatProduct($product->refresh()->load(['farm', 'images']), $rate),
        ]);
    }

    public function destroy(Product $product, ProductImageService $imageService): JsonResponse
    {
        Gate::authorize('delete', $product);

        if ($product->orderDetails()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete product with existing reservation orders.',
            ], 409);
        }

        $imageUrls = $product->images()->pluck('image_url')->all();

        DB::transaction(function () use ($product): void {
            $product->images()->delete();
            $product->cartItems()->delete();
            $product->reviews()->delete();
            $product->delete();
        });

        foreach ($imageUrls as $url) {
            $imageService->deleteByUrl($url);
        }

        return response()->json([
            'success' => true,
            'message' => 'Product deleted.',
        ]);
    }

    public function moderate(ModerateProductRequest $request, Product $product): JsonResponse
    {
        Gate::authorize('moderate', $product);

        $status = $request->validated('publication_status');
        $note = $request->validated('moderation_note');

        $updated = match ($status) {
            'approved' => $this->moderation->approve($request->user(), $product, $note),
            'rejected' => $this->moderation->reject($request->user(), $product, $note),
            'suspended' => $this->moderation->suspend($request->user(), $product, $note),
        };

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'data' => $this->formatProduct($updated->load(['farm', 'images']), $rate),
        ]);
    }

    private function formatProduct(Product $product, int $rateScaled): array
    {
        return [
            ...$product->toArray(),
            'display_prices' => $this->exchangeRates->displayPrices(
                $product->price,
                $product->currency,
                $rateScaled,
            ),
        ];
    }
}
