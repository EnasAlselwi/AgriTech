<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class SupportTicket extends Model
{
    use HasFactory;

    public const ALLOWED_CATEGORIES = [
        'account',
        'farmer_profile',
        'sensor',
        'sensor_readings',
        'plant_diagnosis',
        'product',
        'marketplace',
        'general_inquiry',
        'complaint_suggestion',
        // Legacy categories retained for backward compatibility:
        'technical',
        'farm_management',
        'reservation_order',
        'other',
    ];

    public const ALLOWED_STATUSES = [
        'open',
        'under_review',
        'in_progress',
        'waiting_for_farmer',
        'resolved',
        'closed',
    ];

    public const ALLOWED_PRIORITIES = [
        'low',
        'normal',
        'high',
        'urgent',
    ];

    protected $table = 'support_tickets';

    protected $primaryKey = 'ticket_id';

    protected $fillable = [
        'ticket_number',
        'user_id',
        'issue_type',
        'subject',
        'issue_details',
        'preferred_contact',
        'ticket_status',
        'priority',
        'assigned_to',
        'client_event_id',
        'resolved_at',
    ];

    protected $appends = [
        'id',
        'category',
        'description',
        'status',
    ];

    protected function casts(): array
    {
        return [
            'assigned_to' => 'integer',
            'resolved_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function getIdAttribute(): int
    {
        return (int) $this->attributes['ticket_id'];
    }

    public function getCategoryAttribute(): string
    {
        return (string) ($this->attributes['issue_type'] ?? '');
    }

    public function getDescriptionAttribute(): string
    {
        return (string) ($this->attributes['issue_details'] ?? '');
    }

    public function getStatusAttribute(): string
    {
        return (string) ($this->attributes['ticket_status'] ?? 'open');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id', 'user_id');
    }

    public function assignee(): BelongsTo
    {
        return $this->belongsTo(User::class, 'assigned_to', 'user_id');
    }

    public function replies(): HasMany
    {
        return $this->hasMany(SupportReply::class, 'ticket_id', 'ticket_id')
            ->orderBy('created_at')
            ->orderBy('id');
    }

    public function attachments(): HasMany
    {
        return $this->hasMany(SupportAttachment::class, 'ticket_id', 'ticket_id')
            ->orderBy('created_at')
            ->orderBy('id');
    }
}
