<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shared\StoreSupportTicketRequest;
use App\Http\Requests\Shared\UpdateSupportTicketStatusRequest;
use App\Models\SupportTicket;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class SupportTicketController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $tickets = SupportTicket::query()
            ->where('user_id', $request->user()->user_id)
            ->orderByDesc('created_at')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $tickets,
        ]);
    }

    public function store(StoreSupportTicketRequest $request): JsonResponse
    {
        $ticket = SupportTicket::query()->create([
            ...$request->validated(),
            'user_id' => $request->user()->user_id,
            'ticket_status' => 'open',
        ]);

        return response()->json([
            'success' => true,
            'data' => $ticket,
        ], 201);
    }

    public function show(SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('view', $ticket);

        return response()->json([
            'success' => true,
            'data' => $ticket,
        ]);
    }

    public function adminIndex(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => SupportTicket::query()->with('user')->orderByDesc('created_at')->get(),
        ]);
    }

    public function updateStatus(UpdateSupportTicketStatusRequest $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('updateStatus', $ticket);

        $ticket->ticket_status = $request->validated('ticket_status');
        $ticket->save();

        return response()->json([
            'success' => true,
            'data' => $ticket->refresh(),
        ]);
    }
}
