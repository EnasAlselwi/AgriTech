<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shared\StoreSupportTicketRequest;
use App\Http\Requests\Shared\UpdateSupportTicketStatusRequest;
use App\Models\SupportTicket;
use Illuminate\Database\QueryException;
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
        $data = $request->validated();
        $userId = (int) $request->user()->user_id;
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $data['client_event_id'] = $clientEventId !== '' ? $clientEventId : null;

        if ($data['client_event_id'] !== null) {
            $existing = SupportTicket::query()->where('client_event_id', $data['client_event_id'])->first();
            if ($existing) {
                return $this->resolveExistingTicketResponse($existing, $userId, $data);
            }
        }

        try {
            $ticket = SupportTicket::query()->create([
                ...$data,
                'user_id' => $userId,
                'ticket_status' => 'open',
            ]);
        } catch (QueryException $e) {
            if ($data['client_event_id'] !== null) {
                $existing = SupportTicket::query()->where('client_event_id', $data['client_event_id'])->first();
                if ($existing) {
                    return $this->resolveExistingTicketResponse($existing, $userId, $data);
                }
            }
            throw $e;
        }

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $ticket,
        ], 201);
    }

    /**
     * التحقق من ملكية ومطابقة حمولة تذكرة الدعم عند إعادة إرسال نفس `client_event_id`.
     *
     * @param  array<string, mixed>  $data
     */
    private function resolveExistingTicketResponse(SupportTicket $existing, int $userId, array $data): JsonResponse
    {
        if ((int) $existing->user_id !== $userId) {
            return $this->idempotencyConflictResponse('support_ticket');
        }

        $matches = (string) $existing->issue_type === (string) ($data['issue_type'] ?? '')
            && (string) $existing->issue_details === (string) ($data['issue_details'] ?? '');

        if (! $matches) {
            return $this->idempotencyConflictResponse('support_ticket');
        }

        return response()->json([
            'success' => true,
            'deduplicated' => true,
            'data' => $existing,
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
