<?php

namespace App\Providers;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use App\Contracts\Firebase\FirebaseMessagingInterface;
use App\Contracts\Firebase\FirebaseRealtimeDatabaseInterface;
use App\Contracts\Firebase\FirebaseStorageInterface;
use App\Models\DiseaseCaseLog;
use App\Models\Farm;
use App\Models\Field;
use App\Models\Notification;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\SupportTicket;
use App\Models\User;
use App\Policies\DiseaseCaseLogPolicy;
use App\Policies\FarmPolicy;
use App\Policies\FieldPolicy;
use App\Policies\NotificationPolicy;
use App\Policies\ProductPolicy;
use App\Policies\SensorPolicy;
use App\Policies\SupportTicketPolicy;
use App\Services\Firebase\FirebaseIdTokenVerifier;
use App\Services\Firebase\HttpFirebaseMessagingService;
use App\Services\Firebase\HttpFirebaseRealtimeDatabaseService;
use App\Services\Firebase\HttpFirebaseStorageService;
use Illuminate\Foundation\Console\ServeCommand;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(FirebaseIdTokenVerifierInterface::class, FirebaseIdTokenVerifier::class);
        $this->app->bind(FirebaseStorageInterface::class, HttpFirebaseStorageService::class);
        $this->app->bind(FirebaseRealtimeDatabaseInterface::class, HttpFirebaseRealtimeDatabaseService::class);
        $this->app->bind(FirebaseMessagingInterface::class, HttpFirebaseMessagingService::class);
    }

    public function boot(): void
    {
        Gate::define('admin', fn (User $user): bool => $user->isAdmin());
        Gate::define('farmer', fn (User $user): bool => $user->isFarmer());
        Gate::define('buyer', fn (User $user): bool => $user->isBuyer());

        Gate::policy(Farm::class, FarmPolicy::class);
        Gate::policy(Field::class, FieldPolicy::class);
        Gate::policy(Sensor::class, SensorPolicy::class);
        Gate::policy(Product::class, ProductPolicy::class);
        Gate::policy(DiseaseCaseLog::class, DiseaseCaseLogPolicy::class);
        Gate::policy(SupportTicket::class, SupportTicketPolicy::class);
        Gate::policy(Notification::class, NotificationPolicy::class);

        if ($this->app->runningInConsole() && class_exists(ServeCommand::class)) {
            foreach (['TMP', 'TEMP', 'TMPDIR', 'LOCALAPPDATA'] as $envVar) {
                if (! in_array($envVar, ServeCommand::$passthroughVariables, true)) {
                    ServeCommand::$passthroughVariables[] = $envVar;
                }
            }
        }
    }
}
