<?php

namespace App\Services;

use App\Models\Product;
use App\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Support\Carbon;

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

        return $product->refresh();
    }

    private function assertAdmin(User $user): void
    {
        if (! $user->isAdmin()) {
            throw new AuthorizationException('Only administrators may moderate products.');
        }
    }
}
