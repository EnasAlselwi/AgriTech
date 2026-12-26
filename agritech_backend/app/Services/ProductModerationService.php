<?php

namespace App\Services;

use App\Models\Product;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;

class ProductModerationService
{
    public function __construct(
        private readonly ?NotificationDispatchService $notifications = null,
    ) {}

    public function approve(User $admin, Product $product, ?string $note = null): Product
    {
        $this->assertAdmin($admin);

        $now = Carbon::now();

        $product->publication_status = 'approved';
        $product->published_at = $now;
        $product->moderation_note = $note;
        $product->moderated_by = $admin->user_id;
        $product->moderated_at = $now;
        $product->save();

        $owner = $product->farm?->farmer?->user;
        $isAr = ($owner?->preferred_language ?? 'ar') !== 'en';
        $this->notifyOwner(
            $product,
            $isAr ? 'تم اعتماد المنتج للنشر' : 'Product Approved for Publishing',
            $isAr
                ? "تمت الموافقة على نشر منتجك '{$product->product_name}' في السوق."
                : "Your product '{$product->product_name}' has been approved for the marketplace.",
        );

        return $product->refresh();
    }

    public function reject(User $admin, Product $product, ?string $note = null): Product
    {
        $this->assertAdmin($admin);

        $product->publication_status = 'rejected';
        $product->published_at = null;
        $product->moderation_note = $note;
        $product->moderated_by = $admin->user_id;
        $product->moderated_at = Carbon::now();
        $product->save();

        $owner = $product->farm?->farmer?->user;
        $isAr = ($owner?->preferred_language ?? 'ar') !== 'en';
        $this->notifyOwner(
            $product,
            $isAr ? 'تم رفض نشر المنتج' : 'Product Rejected',
            $isAr
                ? "تم رفض منتجك '{$product->product_name}'".($note ? ": {$note}" : '.')
                : "Your product '{$product->product_name}' was rejected".($note ? ": {$note}" : '.'),
        );

        return $product->refresh();
    }

    public function suspend(User $admin, Product $product, ?string $note = null): Product
    {
        $this->assertAdmin($admin);

        $product->publication_status = 'suspended';
        $product->published_at = null;
        $product->moderation_note = $note;
        $product->moderated_by = $admin->user_id;
        $product->moderated_at = Carbon::now();
        $product->save();

        $owner = $product->farm?->farmer?->user;
        $isAr = ($owner?->preferred_language ?? 'ar') !== 'en';
        $this->notifyOwner(
            $product,
            $isAr ? 'تم إيقاف عرض المنتج' : 'Product Suspended',
            $isAr
                ? "تم إيقاف عرض منتجك '{$product->product_name}' مؤقتاً".($note ? ": {$note}" : '.')
                : "Your product '{$product->product_name}' has been temporarily suspended".($note ? ": {$note}" : '.'),
        );

        return $product->refresh();
    }

    private function notifyOwner(Product $product, string $title, string $message): void
    {
        $owner = $product->farm?->farmer?->user;
        if ($owner === null || ! $owner->notifications_enabled) {
            return;
        }

        $dispatcher = $this->notifications ?? app(NotificationDispatchService::class);
        $dispatcher->notifyUser(
            userId: (int) $owner->user_id,
            title: $title,
            message: $message,
            notificationType: 'system',
            referenceId: (int) $product->product_id,
        );
    }

    private function assertAdmin(User $user): void
    {
        if (! $user->isAdmin()) {
            throw new AuthorizationException('Only administrators may moderate products.');
        }
    }
}
