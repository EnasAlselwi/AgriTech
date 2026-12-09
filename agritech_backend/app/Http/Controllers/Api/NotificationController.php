<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Notification;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $notifications = Notification::query()
            ->where('user_id', $request->user()->user_id)
            ->orderByDesc('notification_timestamp')
            ->paginate(50);

        return response()->json([
            'success' => true,
            'data' => $notifications->items(),
            'meta' => [
                'current_page' => $notifications->currentPage(),
                'last_page' => $notifications->lastPage(),
                'total' => $notifications->total(),
            ],
        ]);
    }

    public function markRead(Notification $notification): JsonResponse
    {
        Gate::authorize('update', $notification);

        $notification->read_status = 'read';
        $notification->save();

        return response()->json([
            'success' => true,
            'data' => $notification->refresh(),
        ]);
    }
}
