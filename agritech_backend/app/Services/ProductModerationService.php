<?php

namespace App\Services;

use App\Jobs\SendFcmNotificationJob;
use App\Models\Notification;
use App\Models\Product;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class ProductModerationService
{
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

        $this->notifyOwner(
            $product,
            'تم اعتماد المنتج للنشر',
            "تمت الموافقة على نشر منتجك '{$product->product_name}' في السوق.",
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

        $this->notifyOwner(
            $product,
            'تم رفض نشر المنتج',
            "تم رفض منتجك '{$product->product_name}'".($note ? ": {$note}" : '.'),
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

        $this->notifyOwner(
            $product,
            'تم إيقاف عرض المنتج',
            "تم إيقاف عرض منتجك '{$product->product_name}' مؤقتاً".($note ? ": {$note}" : '.'),
        );

        return $product->refresh();
    }

    private function notifyOwner(Product $product, string $title, string $message): void
    {
        $ownerUserId = $product->farm?->farmer?->user_id;
        if ($ownerUserId === null) {
            return;
        }

        $notification = Notification::query()->create([
            'user_id' => $ownerUserId,
            'notification_type' => 'system',
            'title' => $title,
            'message' => $message,
            'read_status' => 'unread',
            'notification_timestamp' => Carbon::now()->toDateTimeString(),
            'reference_id' => $product->product_id,
        ]);

        DB::afterCommit(static function () use ($notification): void {
            SendFcmNotificationJob::dispatch($notification->notification_id);
        });
    }

    private function assertAdmin(User $user): void
    {
        if (! $user->isAdmin()) {
            throw new AuthorizationException('Only administrators may moderate products.');
        }
    }
}
