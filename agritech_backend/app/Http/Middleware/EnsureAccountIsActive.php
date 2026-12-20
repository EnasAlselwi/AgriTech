<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureAccountIsActive
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user !== null && $user->account_status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => 'Account is suspended or deactivated.',
            ], 403);
        }

        return $next($request);
    }
}
