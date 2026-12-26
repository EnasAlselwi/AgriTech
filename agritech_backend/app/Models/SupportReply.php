<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SupportReply extends Model
{
    use HasFactory;

    protected $table = 'support_replies';

    protected $fillable = [
        'ticket_id',
        'sender_id',
        'sender_role',
        'message',
        'client_event_id',
        'email_delivery_status',
    ];

    protected function casts(): array
    {
        return [
            'ticket_id' => 'integer',
            'sender_id' => 'integer',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function ticket(): BelongsTo
    {
        return $this->belongsTo(SupportTicket::class, 'ticket_id', 'ticket_id');
    }

    public function sender(): BelongsTo
    {
        return $this->belongsTo(User::class, 'sender_id', 'user_id');
    }
}
