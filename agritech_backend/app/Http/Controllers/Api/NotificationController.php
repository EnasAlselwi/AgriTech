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

    public function unreadCount(Request $request): JsonResponse
    {
        $count = Notification::query()
            ->where('user_id', $request->user()->user_id)
            ->where('read_status', 'unread')
            ->count();

        return response()->json([
            'success' => true,
            'data' => ['unread_count' => $count],
        ]);
    }

    public function markAllRead(Request $request): JsonResponse
    {
        $updated = Notification::query()
            ->where('user_id', $request->user()->user_id)
            ->where('read_status', 'unread')
            ->update(['read_status' => 'read']);

        return response()->json([
            'success' => true,
            'data' => ['updated_count' => $updated],
        ]);
    }

    public function destroy(Notification $notification): JsonResponse
    {
        Gate::authorize('update', $notification);

        $notification->delete();

        return response()->json([
            'success' => true,
            'message' => 'Notification deleted.',
        ]);
    }
}
