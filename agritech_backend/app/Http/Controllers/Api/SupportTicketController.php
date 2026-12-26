<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shared\AssignSupportTicketRequest;
use App\Http\Requests\Shared\StoreSupportReplyRequest;
use App\Http\Requests\Shared\StoreSupportTicketRequest;
use App\Http\Requests\Shared\UpdateSupportTicketStatusRequest;
use App\Models\SupportAttachment;
use App\Models\SupportReply;
use App\Models\SupportTicket;
use App\Models\User;
use App\Services\SupportTicketNotificationService;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\StreamedResponse;

class SupportTicketController extends Controller
{
    private const MAX_ATTACHMENT_KB = 5120;

    private const ALLOWED_ATTACHMENT_MIMES = ['jpg', 'jpeg', 'png', 'pdf'];

    public function __construct(
        private readonly SupportTicketNotificationService $ticketNotifications,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $query = SupportTicket::query()
            ->with(['assignee:user_id,first_name,last_name,role'])
            ->withCount(['replies', 'attachments'])
            ->where('user_id', $request->user()->user_id);

        if ($status = trim((string) $request->query('status', ''))) {
            if (in_array($status, SupportTicket::ALLOWED_STATUSES, true)) {
                $query->where('ticket_status', $status);
            }
        }
        if ($category = trim((string) $request->query('category', ''))) {
            if (in_array($category, SupportTicket::ALLOWED_CATEGORIES, true)) {
                $query->where('issue_type', $category);
            }
        }

        $tickets = $query
            ->orderByDesc('created_at')
            ->orderByDesc('ticket_id')
            ->get()
            ->map(fn (SupportTicket $t) => $this->serializeTicket($t, includeContact: false));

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
        $normalizedEventId = $clientEventId !== '' ? $clientEventId : null;

        if ($normalizedEventId !== null) {
            $existing = SupportTicket::query()->where('client_event_id', $normalizedEventId)->first();
            if ($existing) {
                return $this->resolveExistingTicketResponse($existing, $userId, $data);
            }
        }

        try {
            $ticket = DB::transaction(function () use ($data, $userId, $normalizedEventId): SupportTicket {
                $ticket = SupportTicket::query()->create([
                    'user_id' => $userId,
                    'issue_type' => $data['issue_type'],
                    'subject' => $data['subject'],
                    'issue_details' => $data['issue_details'],
                    'preferred_contact' => $data['preferred_contact'] ?? 'email',
                    'priority' => $data['priority'] ?? 'normal',
                    'ticket_status' => 'open',
                    'client_event_id' => $normalizedEventId,
                ]);

                $ticket->ticket_number = $this->generateUniqueTicketNumber($ticket);
                $ticket->save();

                return $ticket->refresh();
            });
        } catch (QueryException $e) {
            if ($normalizedEventId !== null) {
                $existing = SupportTicket::query()->where('client_event_id', $normalizedEventId)->first();
                if ($existing) {
                    return $this->resolveExistingTicketResponse($existing, $userId, $data);
                }
            }
            throw $e;
        }

        $this->ticketNotifications->notifyStaffNewTicket($ticket);

        $ticket->load(['replies.sender:user_id,first_name,last_name,role', 'attachments', 'assignee:user_id,first_name,last_name,role']);

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $this->serializeTicket($ticket, includeContact: false, includeConversation: true),
        ], 201);
    }

    public function show(Request $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('view', $ticket);

        $ticket->load([
            'user:user_id,first_name,last_name,email,phone,role',
            'assignee:user_id,first_name,last_name,role',
            'replies.sender:user_id,first_name,last_name,role',
            'attachments',
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->serializeTicket(
                $ticket,
                includeContact: $request->user()->isAdmin(),
                includeConversation: true,
            ),
        ]);
    }

    public function storeReply(StoreSupportReplyRequest $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('reply', $ticket);

        $user = $request->user();
        $data = $request->validated();
        $clientEventId = isset($data['client_event_id']) ? trim((string) $data['client_event_id']) : '';
        $normalizedEventId = $clientEventId !== '' ? $clientEventId : null;

        if ($normalizedEventId !== null) {
            $existing = SupportReply::query()->where('client_event_id', $normalizedEventId)->first();
            if ($existing) {
                if ((int) $existing->ticket_id !== (int) $ticket->ticket_id || (int) $existing->sender_id !== (int) $user->user_id) {
                    return $this->idempotencyConflictResponse('support_reply');
                }
                if ((string) $existing->message !== (string) $data['message']) {
                    return $this->idempotencyConflictResponse('support_reply');
                }
                $existing->load('sender:user_id,first_name,last_name,role');

                return response()->json([
                    'success' => true,
                    'deduplicated' => true,
                    'data' => $this->serializeReply($existing),
                ]);
            }
        }

        // Always derive sender_role server-side — never trust client input!
        $senderRole = $user->isAdmin() ? 'admin' : ($user->isBuyer() ? 'buyer' : 'farmer');

        try {
            $reply = SupportReply::query()->create([
                'ticket_id' => $ticket->ticket_id,
                'sender_id' => $user->user_id,
                'sender_role' => $senderRole,
                'message' => $data['message'],
                'client_event_id' => $normalizedEventId,
                'email_delivery_status' => 'not_applicable',
            ]);
        } catch (QueryException $e) {
            if ($normalizedEventId !== null) {
                $existing = SupportReply::query()->where('client_event_id', $normalizedEventId)->first();
                if ($existing) {
                    if ((int) $existing->ticket_id !== (int) $ticket->ticket_id || (int) $existing->sender_id !== (int) $user->user_id || (string) $existing->message !== (string) $data['message']) {
                        return $this->idempotencyConflictResponse('support_reply');
                    }
                    $existing->load('sender:user_id,first_name,last_name,role');

                    return response()->json([
                        'success' => true,
                        'deduplicated' => true,
                        'data' => $this->serializeReply($existing),
                    ]);
                }
            }
            throw $e;
        }

        $requestingInfo = (bool) ($data['request_more_info'] ?? false);
        if ($user->isAdmin()) {
            $requestedStatus = $data['status'] ?? null;
            if ($requestingInfo && $requestedStatus === null) {
                $requestedStatus = 'waiting_for_farmer';
            }
            if ($requestedStatus !== null && in_array($requestedStatus, SupportTicket::ALLOWED_STATUSES, true)) {
                $ticket->ticket_status = $requestedStatus;
                $ticket->resolved_at = $requestedStatus === 'resolved' ? now() : ($requestedStatus === 'closed' ? $ticket->resolved_at : null);
            } elseif ($ticket->ticket_status === 'open') {
                $ticket->ticket_status = 'under_review';
            }
            $ticket->save();

            // Honest email notification check when farmer prefers email
            $emailStatus = $this->ticketNotifications->sendAdminReplyEmailIfPreferred($ticket, $reply);
            $reply->email_delivery_status = $emailStatus;
            $reply->save();

            $this->ticketNotifications->notifyOwnerAdminReply($ticket, $requestingInfo);
        } else {
            // Farmer replied while ticket waited for info -> reopen to in_progress automatically
            if ($ticket->ticket_status === 'waiting_for_farmer') {
                $ticket->ticket_status = 'in_progress';
                $ticket->save();
            } else {
                $ticket->touch();
            }
            $this->ticketNotifications->notifyStaffOwnerReply($ticket);
        }

        $reply->load('sender:user_id,first_name,last_name,role');

        return response()->json([
            'success' => true,
            'deduplicated' => false,
            'data' => $this->serializeReply($reply),
            'ticket_status' => $ticket->ticket_status,
            'email_delivery_status' => $reply->email_delivery_status,
        ], 201);
    }

    public function storeAttachment(Request $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('attach', $ticket);

        $validated = $request->validate([
            'file' => [
                'required',
                'file',
                'max:'.self::MAX_ATTACHMENT_KB,
                'mimes:'.implode(',', self::ALLOWED_ATTACHMENT_MIMES),
            ],
        ]);

        $file = $validated['file'];
        $safeExt = strtolower($file->getClientOriginalExtension());
        $originalName = Str::limit(basename((string) $file->getClientOriginalName()), 180, '');
        $storageName = Str::uuid()->toString().'.'.$safeExt;
        $path = $file->storeAs("support_attachments/{$ticket->ticket_id}", $storageName, 'local');

        $attachment = SupportAttachment::query()->create([
            'ticket_id' => $ticket->ticket_id,
            'uploaded_by' => $request->user()->user_id,
            'file_path' => $path,
            'file_name' => $originalName !== '' ? $originalName : $storageName,
            'file_type' => (string) $file->getMimeType(),
            'file_size' => (int) $file->getSize(),
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->serializeAttachment($attachment),
        ], 201);
    }

    public function downloadAttachment(SupportTicket $ticket, SupportAttachment $attachment): StreamedResponse|JsonResponse
    {
        Gate::authorize('view', $ticket);

        if ((int) $attachment->ticket_id !== (int) $ticket->ticket_id) {
            return response()->json(['success' => false, 'message' => 'Attachment not found.'], 404);
        }

        if (! Storage::disk('local')->exists($attachment->file_path)) {
            return response()->json(['success' => false, 'message' => 'File not found on server.'], 404);
        }

        return Storage::disk('local')->download(
            $attachment->file_path,
            $attachment->file_name,
        );
    }

    public function adminIndex(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $query = SupportTicket::query()
            ->with([
                'user:user_id,first_name,last_name,email,phone,role',
                'assignee:user_id,first_name,last_name,role',
            ])
            ->withCount(['replies', 'attachments']);

        if ($status = trim((string) $request->query('status', ''))) {
            if (in_array($status, SupportTicket::ALLOWED_STATUSES, true)) {
                $query->where('ticket_status', $status);
            }
        }
        if ($category = trim((string) $request->query('category', ''))) {
            if (in_array($category, SupportTicket::ALLOWED_CATEGORIES, true)) {
                $query->where('issue_type', $category);
            }
        }
        if ($search = trim((string) $request->query('search', ''))) {
            $like = '%'.$search.'%';
            $query->where(function ($sub) use ($like): void {
                $sub->where('ticket_number', 'like', $like)
                    ->orWhere('subject', 'like', $like)
                    ->orWhere('issue_details', 'like', $like);
            });
        }

        $tickets = $query
            ->orderByDesc('updated_at')
            ->orderByDesc('ticket_id')
            ->get()
            ->map(fn (SupportTicket $t) => $this->serializeTicket($t, includeContact: true));

        $rawCounts = SupportTicket::query()
            ->select('ticket_status', DB::raw('COUNT(*) as total'))
            ->groupBy('ticket_status')
            ->pluck('total', 'ticket_status')
            ->all();

        $counts = [];
        foreach (SupportTicket::ALLOWED_STATUSES as $st) {
            $counts[$st] = (int) ($rawCounts[$st] ?? 0);
        }
        $counts['total'] = array_sum($counts);

        return response()->json([
            'success' => true,
            'data' => $tickets,
            'counts' => $counts,
        ]);
    }

    public function adminShow(SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('admin');

        $ticket->load([
            'user:user_id,first_name,last_name,email,phone,role',
            'assignee:user_id,first_name,last_name,role',
            'replies.sender:user_id,first_name,last_name,role',
            'attachments',
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->serializeTicket($ticket, includeContact: true, includeConversation: true),
        ]);
    }

    public function adminStaff(): JsonResponse
    {
        Gate::authorize('admin');

        $staff = User::query()
            ->where('role', 'admin')
            ->where('account_status', 'active')
            ->orderBy('first_name')
            ->get(['user_id', 'first_name', 'last_name', 'role'])
            ->map(fn (User $u) => [
                'user_id' => (int) $u->user_id,
                'full_name' => trim($u->first_name.' '.$u->last_name),
                'role' => $u->role,
            ]);

        return response()->json([
            'success' => true,
            'data' => $staff,
        ]);
    }

    public function updateStatus(UpdateSupportTicketStatusRequest $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('updateStatus', $ticket);

        $newStatus = (string) $request->validated('ticket_status');
        $oldStatus = (string) $ticket->ticket_status;
        $ticket->ticket_status = $newStatus;
        if ($newStatus === 'resolved') {
            $ticket->resolved_at = now();
        } elseif (! in_array($newStatus, ['resolved', 'closed'], true)) {
            $ticket->resolved_at = null;
        }
        $ticket->save();

        if ($oldStatus !== $newStatus) {
            $this->ticketNotifications->notifyOwnerStatusChanged($ticket, $newStatus);
        }

        $ticket->load([
            'user:user_id,first_name,last_name,email,phone,role',
            'assignee:user_id,first_name,last_name,role',
            'replies.sender:user_id,first_name,last_name,role',
            'attachments',
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->serializeTicket($ticket, includeContact: true, includeConversation: true),
        ]);
    }

    public function assign(AssignSupportTicketRequest $request, SupportTicket $ticket): JsonResponse
    {
        Gate::authorize('assign', $ticket);

        $assignedTo = $request->validated('assigned_to');
        if ($assignedTo !== null) {
            $staff = User::query()
                ->where('user_id', (int) $assignedTo)
                ->where('role', 'admin')
                ->where('account_status', 'active')
                ->first();

            if (! $staff) {
                return response()->json([
                    'success' => false,
                    'message' => 'Tickets can only be assigned to active support administrators.',
                ], 422);
            }
            $ticket->assigned_to = (int) $staff->user_id;
        } else {
            $ticket->assigned_to = null;
        }

        $ticket->save();
        $ticket->load([
            'user:user_id,first_name,last_name,email,phone,role',
            'assignee:user_id,first_name,last_name,role',
            'replies.sender:user_id,first_name,last_name,role',
            'attachments',
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->serializeTicket($ticket, includeContact: true, includeConversation: true),
        ]);
    }

    /**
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

        $existing->load(['replies.sender:user_id,first_name,last_name,role', 'attachments', 'assignee:user_id,first_name,last_name,role']);

        return response()->json([
            'success' => true,
            'deduplicated' => true,
            'data' => $this->serializeTicket($existing, includeContact: false, includeConversation: true),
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

    private function generateUniqueTicketNumber(SupportTicket $ticket): string
    {
        $year = now()->format('Y');
        $seq = str_pad((string) $ticket->ticket_id, 6, '0', STR_PAD_LEFT);
        $candidate = "AT-{$year}-{$seq}";
        while (SupportTicket::query()->where('ticket_number', $candidate)->where('ticket_id', '!=', $ticket->ticket_id)->exists()) {
            $candidate = "AT-{$year}-".strtoupper(Str::random(6));
        }

        return $candidate;
    }

    /**
     * @return array<string, mixed>
     */
    private function serializeTicket(
        SupportTicket $ticket,
        bool $includeContact,
        bool $includeConversation = false,
    ): array {
        $payload = [
            'id' => (int) $ticket->ticket_id,
            'ticket_id' => (int) $ticket->ticket_id,
            'ticket_number' => $ticket->ticket_number ?: ('AT-'.now()->format('Y').'-'.str_pad((string) $ticket->ticket_id, 6, '0', STR_PAD_LEFT)),
            'user_id' => (int) $ticket->user_id,
            'issue_type' => (string) $ticket->issue_type,
            'category' => (string) $ticket->issue_type,
            'subject' => (string) $ticket->subject,
            'issue_details' => (string) $ticket->issue_details,
            'description' => (string) $ticket->issue_details,
            'preferred_contact' => (string) ($ticket->preferred_contact ?? 'email'),
            'ticket_status' => (string) $ticket->ticket_status,
            'status' => (string) $ticket->ticket_status,
            'priority' => (string) ($ticket->priority ?? 'normal'),
            'assigned_to' => $ticket->assigned_to !== null ? (int) $ticket->assigned_to : null,
            'assignee' => $ticket->relationLoaded('assignee') && $ticket->assignee
                ? [
                    'user_id' => (int) $ticket->assignee->user_id,
                    'full_name' => trim($ticket->assignee->first_name.' '.$ticket->assignee->last_name),
                ]
                : null,
            'replies_count' => isset($ticket->replies_count)
                ? (int) $ticket->replies_count
                : ($ticket->relationLoaded('replies') ? $ticket->replies->count() : 0),
            'attachments_count' => isset($ticket->attachments_count)
                ? (int) $ticket->attachments_count
                : ($ticket->relationLoaded('attachments') ? $ticket->attachments->count() : 0),
            'client_event_id' => $ticket->client_event_id,
            'created_at' => $ticket->created_at?->toIso8601String(),
            'updated_at' => $ticket->updated_at?->toIso8601String(),
            'resolved_at' => $ticket->resolved_at?->toIso8601String(),
        ];

        if ($includeContact && $ticket->relationLoaded('user') && $ticket->user) {
            $payload['user'] = [
                'user_id' => (int) $ticket->user->user_id,
                'full_name' => trim($ticket->user->first_name.' '.$ticket->user->last_name),
                'role' => (string) $ticket->user->role,
                'email' => (string) $ticket->user->email,
                'phone' => $ticket->user->phone,
            ];
            $payload['contact_capabilities'] = [
                'email_configured' => ! in_array((string) config('mail.default', 'log'), ['log', 'array', 'null', ''], true),
                'sms_configured' => false,
                'whatsapp_configured' => false,
            ];
        }

        if ($includeConversation) {
            $payload['replies'] = $ticket->relationLoaded('replies')
                ? $ticket->replies->map(fn (SupportReply $r) => $this->serializeReply($r))->values()->all()
                : [];
            $payload['attachments'] = $ticket->relationLoaded('attachments')
                ? $ticket->attachments->map(fn (SupportAttachment $a) => $this->serializeAttachment($a))->values()->all()
                : [];
        }

        return $payload;
    }

    /**
     * @return array<string, mixed>
     */
    private function serializeReply(SupportReply $reply): array
    {
        return [
            'id' => (int) $reply->id,
            'ticket_id' => (int) $reply->ticket_id,
            'sender_id' => (int) $reply->sender_id,
            'sender_role' => (string) $reply->sender_role,
            'sender_name' => $reply->relationLoaded('sender') && $reply->sender
                ? trim($reply->sender->first_name.' '.$reply->sender->last_name)
                : null,
            'message' => (string) $reply->message,
            'email_delivery_status' => $reply->email_delivery_status,
            'created_at' => $reply->created_at?->toIso8601String(),
            'updated_at' => $reply->updated_at?->toIso8601String(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function serializeAttachment(SupportAttachment $attachment): array
    {
        return [
            'id' => (int) $attachment->id,
            'ticket_id' => (int) $attachment->ticket_id,
            'uploaded_by' => (int) $attachment->uploaded_by,
            'file_name' => (string) $attachment->file_name,
            'file_type' => (string) $attachment->file_type,
            'file_size' => (int) $attachment->file_size,
            'created_at' => $attachment->created_at?->toIso8601String(),
            'download_url' => "/api/v1/support/tickets/{$attachment->ticket_id}/attachments/{$attachment->id}",
        ];
    }
}
