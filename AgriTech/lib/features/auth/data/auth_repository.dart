import '../../../core/auth/auth_user.dart';
import '../../../core/errors/api_exception.dart';
import '../../../services/storage/secure_token_storage.dart';
import 'auth_service.dart';
import 'social_auth_provider_client.dart';

/// Result of attempting to restore an authenticated session on app restart.
class SessionRestoreResult {
  const SessionRestoreResult({
    this.user,
    this.tokenExpired = false,
    this.networkError = false,
  });

  final AuthUser? user;
  final bool tokenExpired;
  final bool networkError;

  bool get isAuthenticated => user != null;
}

/// High-level authentication repository coordinating:
/// - Email/password login and buyer/farmer registration against Laravel
/// - Google and Facebook Firebase Authentication exchanged for Sanctum tokens
/// - Secure Sanctum token persistence via [TokenStorage]
/// - Verified user profile hydration (`GET /api/v1/auth/me`)
/// - Session restoration, expired token cleanup, and logout
class AuthRepository {
  AuthRepository({
    required AuthService authService,
    required TokenStorage tokenStorage,
    required SocialIdentityClient socialIdentityClient,
  }) : _authService = authService,
       _tokenStorage = tokenStorage,
       _socialIdentityClient = socialIdentityClient;

  final AuthService _authService;
  final TokenStorage _tokenStorage;
  final SocialIdentityClient _socialIdentityClient;

  Future<AuthUser> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final session = await _authService.login(email: email, password: password);
    return _persistSessionAndFetchProfile(session);
  }

  bool lastVerificationEmailSent = true;
  String? lastVerificationMailDelivery;

  Future<AuthUser> registerWithEmail({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String? phone,
    required UserRole role,
  }) async {
    final session = await _authService.register(
      username: username,
      firstName: firstName,
      lastName: lastName,
      email: email,
      password: password,
      phone: phone,
      role: role,
    );
    lastVerificationEmailSent = session.verificationEmailSent;
    lastVerificationMailDelivery = session.mailDelivery;
    return _persistSessionAndFetchProfile(session);
  }

  /// Complete Google -> Firebase ID Token -> Laravel `POST /api/v1/auth/social`
  /// -> Sanctum token storage -> `GET /api/v1/auth/me` flow.
  Future<AuthUser> signInWithGoogle() async {
    final firebaseIdToken = await _socialIdentityClient
        .signInWithGoogleAndGetIdToken();
    try {
      final session = await _authService.socialLogin(
        provider: SocialAuthProvider.google,
        firebaseIdToken: firebaseIdToken,
      );
      return await _persistSessionAndFetchProfile(session);
    } catch (_) {
      // Ensure Firebase session does not linger if Laravel rejects the account
      // (e.g., farmer/admin 403, conflict 409, or unverified email).
      await _socialIdentityClient.signOut();
      rethrow;
    }
  }

  /// Complete Facebook -> Firebase ID Token -> Laravel `POST /api/v1/auth/social`
  /// (`provider: "facebook"`) -> Sanctum token storage -> `GET /api/v1/auth/me`.
  Future<AuthUser> signInWithFacebook() async {
    final firebaseIdToken = await _socialIdentityClient
        .signInWithFacebookAndGetIdToken();
    try {
      final session = await _authService.socialLogin(
        provider: SocialAuthProvider.facebook,
        firebaseIdToken: firebaseIdToken,
      );
      return await _persistSessionAndFetchProfile(session);
    } catch (_) {
      await _socialIdentityClient.signOut();
      rethrow;
    }
  }

  /// Fetches the verified user profile using the stored Laravel Sanctum token.
  Future<AuthUser> getCurrentUser() => _authService.fetchCurrentUser();

  /// Updates the authenticated user's profile in Laravel (`PATCH /users/me`
  /// plus `/farmers/me` or `/buyers/me` as applicable) and returns the fresh
  /// server-verified [AuthUser].
  Future<AuthUser> updateProfile({
    required UserRole role,
    required String fullName,
    String? phone,
    String? username,
    String? governorate,
    String? district,
  }) async {
    final (firstName, lastName) = _splitFullName(fullName);
    final trimmedPhone = phone?.trim();

    var updated = await _authService.updateUserProfile(
      username: username,
      firstName: firstName,
      lastName: lastName,
      phone: trimmedPhone,
      includePhone: phone != null,
    );

    final trimmedName = fullName.trim();
    if (role == UserRole.farmer && trimmedName.isNotEmpty) {
      await _authService.updateFarmerProfile(
        fullName: trimmedName,
        governorate: governorate,
        district: district,
      );
      updated = await _authService.fetchCurrentUser();
    } else if (role == UserRole.buyer) {
      final hasPhone = trimmedPhone != null && trimmedPhone.isNotEmpty;
      if (trimmedName.isNotEmpty || hasPhone) {
        await _authService.updateBuyerProfile(
          buyerName: trimmedName.isNotEmpty ? trimmedName : null,
          profileStatus: hasPhone ? 'complete' : null,
        );
        updated = await _authService.fetchCurrentUser();
      }
    }

    return updated;
  }

  (String firstName, String lastName) _splitFullName(String rawName) {
    final parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return ('', '');
    if (parts.length == 1) return (parts.first, parts.first);
    return (parts.first, parts.sublist(1).join(' '));
  }

  /// Restores an existing session on app startup if a Sanctum token is stored.
  ///
  /// - If no token exists: returns unauthenticated.
  /// - If token is expired/revoked (`401`) or account suspended (`403`): clears
  ///   stored token and returns `tokenExpired: true`.
  /// - If a network error occurs: preserves the token so offline-first sessions
  ///   are not destructively wiped on transient connectivity loss.
  Future<SessionRestoreResult> restoreSession() async {
    String? token;
    try {
      token = await _tokenStorage.readToken();
    } catch (_) {
      return const SessionRestoreResult();
    }

    if (token == null || token.isEmpty) {
      return const SessionRestoreResult();
    }

    try {
      final user = await _authService.fetchCurrentUser(
        skipUnauthorizedCallback: true,
      );
      if (!user.isActive) {
        await _tokenStorage.deleteToken();
        return const SessionRestoreResult(tokenExpired: true);
      }
      return SessionRestoreResult(user: user);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _tokenStorage.deleteToken();
        return const SessionRestoreResult(tokenExpired: true);
      }
      if (e.isNetworkOrTimeout) {
        return const SessionRestoreResult(networkError: true);
      }
      return const SessionRestoreResult();
    } catch (_) {
      return const SessionRestoreResult();
    }
  }

  /// Revokes the active Sanctum token on the backend (best-effort) and wipes
  /// local secure storage and social provider sessions.
  Future<void> logout() async {
    final token = await _tokenStorage.readToken();
    if (token != null && token.isNotEmpty) {
      try {
        await _authService.logout();
      } catch (_) {
        // Always complete local cleanup even if offline or token already expired.
      }
    }
    await _tokenStorage.deleteToken();
    await _socialIdentityClient.signOut();
  }

  Future<void> forgotPassword({required String email}) =>
      _authService.forgotPassword(email: email);

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) => _authService.resetPassword(
    email: email,
    code: code,
    password: password,
    passwordConfirmation: passwordConfirmation,
  );

  Future<String?> sendEmailVerificationCode() async {
    try {
      final delivery = await _authService.sendEmailVerificationCode();
      lastVerificationEmailSent = true;
      lastVerificationMailDelivery = delivery;
      return delivery;
    } catch (_) {
      lastVerificationEmailSent = false;
      lastVerificationMailDelivery = 'failed';
      rethrow;
    }
  }

  Future<AuthUser> verifyEmailCode({required String code}) =>
      _authService.verifyEmailCode(code: code);

  Future<void> changePassword({
    String? currentPassword,
    required String password,
    required String passwordConfirmation,
  }) => _authService.changePassword(
    currentPassword: currentPassword,
    password: password,
    passwordConfirmation: passwordConfirmation,
  );

  Future<AuthUser> updatePreferences({
    String? preferredLanguage,
    bool? notificationsEnabled,
  }) => _authService.updatePreferences(
    preferredLanguage: preferredLanguage,
    notificationsEnabled: notificationsEnabled,
  );

  Future<void> logoutAll() async {
    try {
      await _authService.logoutAll();
    } catch (_) {}
    await _tokenStorage.deleteToken();
    await _socialIdentityClient.signOut();
  }

  Future<void> deleteAccount({String? password}) async {
    await _authService.deleteAccount(password: password);
    await _tokenStorage.deleteToken();
    await _socialIdentityClient.signOut();
  }

  /// Clears local token immediately when an expired/revoked token is detected.
  Future<void> clearLocalSession() async {
    await _tokenStorage.deleteToken();
    await _socialIdentityClient.signOut();
  }

  Future<AuthUser> _persistSessionAndFetchProfile(AuthSession session) async {
    // Store ONLY the Laravel Sanctum access token — never the Firebase ID token.
    await _tokenStorage.saveToken(session.token);

    try {
      return await _authService.fetchCurrentUser(
        skipUnauthorizedCallback: true,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _tokenStorage.deleteToken();
        rethrow;
      }
      // If `/auth/me` fails transiently right after login/register succeeded,
      // fall back to the verified user object returned inside the auth response.
      return session.user;
    }
  }
}
