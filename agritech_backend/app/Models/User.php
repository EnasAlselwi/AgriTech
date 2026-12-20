<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable, SoftDeletes;

    protected $table = 'users';

    protected $primaryKey = 'user_id';

    protected $authPasswordName = 'password_hash';

    protected $rememberTokenName = '';

    protected $fillable = [
        'username',
        'first_name',
        'last_name',
        'email',
        'email_verified_at',
        'password_hash',
        'phone',
        'firebase_uid',
        'role',
        'account_status',
        'preferred_language',
        'notifications_enabled',
        'avatar_url',
        'registration_date',
    ];

    protected $hidden = [
        'password_hash',
        'firebase_uid',
    ];

    public function getAuthPasswordName(): string
    {
        return 'password_hash';
    }

    public function getAuthPassword(): string
    {
        return (string) $this->password_hash;
    }

    public function getRememberTokenName(): string
    {
        return '';
    }

    protected function casts(): array
    {
        return [
            'password_hash' => 'hashed',
            'email_verified_at' => 'datetime',
            'notifications_enabled' => 'boolean',
            'registration_date' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
            'deleted_at' => 'datetime',
        ];
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isFarmer(): bool
    {
        return $this->role === 'farmer';
    }

    public function isBuyer(): bool
    {
        return $this->role === 'buyer';
    }

    public function farmer(): HasOne
    {
        return $this->hasOne(Farmer::class, 'user_id', 'user_id');
    }

    public function buyer(): HasOne
    {
        return $this->hasOne(Buyer::class, 'user_id', 'user_id');
    }

    public function appNotifications(): HasMany
    {
        return $this->hasMany(Notification::class, 'user_id', 'user_id');
    }

    public function deviceTokens(): HasMany
    {
        return $this->hasMany(UserDeviceToken::class, 'user_id', 'user_id');
    }

    public function supportTickets(): HasMany
    {
        return $this->hasMany(SupportTicket::class, 'user_id', 'user_id');
    }

    public function moderatedProducts(): HasMany
    {
        return $this->hasMany(Product::class, 'moderated_by', 'user_id');
    }

    public function updatedSettings(): HasMany
    {
        return $this->hasMany(Setting::class, 'updated_by', 'user_id');
    }
}
