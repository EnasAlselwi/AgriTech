<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Marketplace\ModerateProductRequest;
use App\Http\Requests\Marketplace\StoreProductRequest;
use App\Http\Requests\Marketplace\UpdateProductRequest;
use App\Models\Farm;
use App\Models\Product;
use App\Services\ExchangeRateService;
use App\Services\ProductModerationService;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ProductController extends Controller
{
    public function __construct(
        private readonly ExchangeRateService $exchangeRates,
        private readonly ProductModerationService $moderation,
    ) {}

    public function indexPublic(): JsonResponse
    {
        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        $products = Product::approved()
            ->with(['farm.farmer', 'images'])
            ->orderByDesc('published_at')
            ->get()
            ->map(fn (Product $p): array => $this->formatProduct($p, $rate));

        return response()->json([
            'success' => true,
            'data' => $products,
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
            $existing = Product::query()->with('farm')->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingProductResponse($existing, $farm, $data);
            }
        }

        // تعيين حالة النشر الأولية صراحةً لكونها خارج $fillable حمايةً من التعديل الجماعي
        $product = new Product([
            ...$data,
            'published_at' => null,
        ]);
        $product->publication_status = 'pending';

        try {
            $product->save();
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = Product::query()->with('farm')->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingProductResponse($existing, $farm, $data);
                }
            }
            throw $e;
        }

        $rate = $this->exchangeRates->getCurrentRate()['rate_scaled'];

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $this->formatProduct($product->load(['farm', 'images']), $rate),
        ], 201);
    }

    /**
     * التحقق من ملكية ومطابقة حمولة المنتج عند إعادة إرسال نفس `client_event_id`.
     *
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingProductResponse(Product $existing, Farm $farm, array $data): JsonResponse
    {
        if ((int) ($existing->farm?->farmer_id ?? 0) !== (int) $farm->farmer_id) {
            return $this->idempotencyConflictResponse('product');
        }

        $matches = (int) $existing->farm_id === (int) $data['farm_id']
            && (string) $existing->product_name === (string) ($data['product_name'] ?? '')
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

    public function destroy(Product $product): JsonResponse
    {
        Gate::authorize('delete', $product);

        $product->delete();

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
