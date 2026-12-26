import '../../../core/auth/auth_user.dart';
import '../../../core/config/api_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../services/network/api_client.dart';
import '../../../core/localization/app_strings.dart';

/// Low-level HTTP service implementing the Laravel OpenAPI v2.0.0 authentication
/// endpoints (`/api/v1/auth/*`).
class AuthService {
  const AuthService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// `POST /api/v1/auth/login`
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      ApiConfig.authLoginPath,
      requiresAuth: false,
      data: {'email': email.trim().toLowerCase(), 'password': password},
    );
    return _parseSession(response);
  }

  /// `POST /api/v1/auth/register`
  ///
  /// Mobile app registration is exclusively for farmers (`role = farmer`).
  /// Buyer accounts must register through the web marketplace.
  Future<AuthSession> register({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String? phone,
    UserRole role = UserRole.farmer,
  }) async {
    if (role == UserRole.admin) {
      throw ApiException(
        type: ApiErrorType.forbidden,
        userMessageAr: AppStrings.tr('لا يمكن تسجيل حساب مسؤول نظام من التطبيق.'),
      );
    }
    if (role == UserRole.buyer) {
      throw ApiException(
        type: ApiErrorType.forbidden,
        userMessageAr: AppStrings.tr(
          'تسجيل حسابات المشترين متاح عبر منصة السوق الإلكترونية فقط. هذا التطبيق مخصص للمزارعين.',
        ),
      );
    }

    final payload = <String, dynamic>{
      'username': username.trim(),
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'role': UserRole.farmer.apiValue,
    };

    final trimmedPhone = phone?.trim();
    if (trimmedPhone != null && trimmedPhone.isNotEmpty) {
      payload['phone'] = trimmedPhone;
    }

    final response = await _apiClient.post(
      ApiConfig.authRegisterPath,
      requiresAuth: false,
      headers: const {'X-Client-Platform': 'mobile'},
      data: payload,
    );
    return _parseSession(response);
  }

  /// `POST /api/v1/auth/social`
  ///
  /// Sends `X-Client-Platform: mobile` for Google so Laravel enforces
  /// farmer-only new registrations while preserving existing Facebook behavior.
  Future<AuthSession> socialLogin({
    required SocialAuthProvider provider,
    required String firebaseIdToken,
  }) async {
    final response = await _apiClient.post(
      ApiConfig.authSocialPath,
      requiresAuth: false,
      headers: provider == SocialAuthProvider.google
          ? const {'X-Client-Platform': 'mobile'}
          : null,
      data: {'provider': provider.apiValue, 'id_token': firebaseIdToken},
    );
    return _parseSession(response);
  }

  /// `POST /api/v1/auth/google` (preserved alias if explicitly needed).
  Future<AuthSession> googleLogin({required String firebaseIdToken}) async {
    final response = await _apiClient.post(
      ApiConfig.authGooglePath,
      requiresAuth: false,
      headers: const {'X-Client-Platform': 'mobile'},
      data: {'id_token': firebaseIdToken},
    );
    return _parseSession(response);
  }

  /// `GET /api/v1/auth/me`
  Future<AuthUser> fetchCurrentUser({
    bool skipUnauthorizedCallback = false,
  }) async {
    final response = await _apiClient.get(
      ApiConfig.authMePath,
      requiresAuth: true,
      skipUnauthorizedCallback: skipUnauthorizedCallback,
    );
    final rawData = response['data'];
    if (rawData is Map<String, dynamic>) {
      return AuthUser.fromJson(rawData);
    }
    if (rawData is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(rawData));
    }
    throw ApiException(
      type: ApiErrorType.unknown,
      userMessageAr: AppStrings.tr('تعذر قراءة بيانات المستخدم من الخادم.'),
    );
  }

  /// `POST /api/v1/auth/logout`
  Future<void> logout() async {
    await _apiClient.post(
      ApiConfig.authLogoutPath,
      requiresAuth: true,
      skipUnauthorizedCallback: true,
    );
  }

  /// `PATCH /api/v1/users/me`
  Future<AuthUser> updateUserProfile({
    String? username,
    String? firstName,
    String? lastName,
    String? phone,
    bool includePhone = false,
  }) async {
    final payload = <String, dynamic>{};
    if (username != null && username.trim().isNotEmpty) {
      payload['username'] = username.trim();
    }
    if (firstName != null && firstName.trim().isNotEmpty) {
      payload['first_name'] = firstName.trim();
    }
    if (lastName != null && lastName.trim().isNotEmpty) {
      payload['last_name'] = lastName.trim();
    }
    if (includePhone) {
      final trimmed = phone?.trim();
      payload['phone'] = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    final response = await _apiClient.patch(
      '/users/me',
      requiresAuth: true,
      data: payload,
    );
    final rawData = response['data'];
    if (rawData is Map<String, dynamic>) {
      return AuthUser.fromJson(rawData);
    }
    if (rawData is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(rawData));
    }
    throw ApiException(
      type: ApiErrorType.unknown,
      userMessageAr: AppStrings.tr('تعذر تحديث بيانات المستخدم على الخادم.'),
    );
  }

  /// `PATCH /api/v1/farmers/me`
  Future<void> updateFarmerProfile({
    required String fullName,
    String? governorate,
    String? district,
  }) async {
    final data = <String, dynamic>{'full_name': fullName.trim()};
    if (governorate != null) data['governorate'] = governorate.trim();
    if (district != null) data['district'] = district.trim();
    await _apiClient.patch(
      '/farmers/me',
      requiresAuth: true,
      data: data,
    );
  }

  /// `POST /api/v1/auth/forgot-password`
  Future<void> forgotPassword({required String email}) async {
    await _apiClient.post(
      '/auth/forgot-password',
      requiresAuth: false,
      data: {'email': email.trim().toLowerCase()},
    );
  }

  /// `POST /api/v1/auth/reset-password`
  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _apiClient.post(
      '/auth/reset-password',
      requiresAuth: false,
      data: {
        'email': email.trim().toLowerCase(),
        'code': code.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  /// `POST /api/v1/auth/email/verification-notification`
  /// Returns Laravel's `data.mail_delivery` status (`accepted_by_mailer` | `logged_locally`).
  Future<String?> sendEmailVerificationCode() async {
    final response = await _apiClient.post(
      '/auth/email/verification-notification',
      requiresAuth: true,
    );
    final rawData = response['data'];
    if (rawData is Map) {
      return rawData['mail_delivery']?.toString();
    }
    return null;
  }

  /// `POST /api/v1/auth/email/verify`
  Future<AuthUser> verifyEmailCode({required String code}) async {
    final response = await _apiClient.post(
      '/auth/email/verify',
      requiresAuth: true,
      data: {'code': code.trim()},
    );
    final rawData = response['data'];
    if (rawData is Map<String, dynamic>) {
      return AuthUser.fromJson(rawData);
    }
    if (rawData is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(rawData));
    }
    throw ApiException(
      type: ApiErrorType.unknown,
      userMessageAr: AppStrings.tr('تعذر تأكيد البريد الإلكتروني.'),
    );
  }

  /// `PATCH /api/v1/users/me/password`
  Future<void> changePassword({
    String? currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _apiClient.patch(
      '/users/me/password',
      requiresAuth: true,
      data: {
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  /// `POST /api/v1/auth/logout-all`
  Future<void> logoutAll() async {
    await _apiClient.post('/auth/logout-all', requiresAuth: true);
  }

  /// `PATCH /api/v1/users/me/preferences`
  Future<AuthUser> updatePreferences({
    String? preferredLanguage,
    bool? notificationsEnabled,
  }) async {
    final payload = <String, dynamic>{};
    if (preferredLanguage != null) {
      payload['preferred_language'] = preferredLanguage;
    }
    if (notificationsEnabled != null) {
      payload['notifications_enabled'] = notificationsEnabled;
    }
    final response = await _apiClient.patch(
      '/users/me/preferences',
      requiresAuth: true,
      data: payload,
    );
    final rawData = response['data'];
    if (rawData is Map<String, dynamic>) {
      return AuthUser.fromJson(rawData);
    }
    if (rawData is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(rawData));
    }
    throw ApiException(
      type: ApiErrorType.unknown,
      userMessageAr: AppStrings.tr('تعذر حفظ التفضيلات.'),
    );
  }

  /// `DELETE /api/v1/users/me`
  Future<void> deleteAccount({String? password}) async {
    await _apiClient.delete(
      '/users/me',
      requiresAuth: true,
      data: {
        if (password != null && password.isNotEmpty) 'password': password,
      },
    );
  }

  /// `PATCH /api/v1/buyers/me`
  Future<void> updateBuyerProfile({
    String? buyerName,
    String? profileStatus,
  }) async {
    final payload = <String, dynamic>{};
    if (buyerName != null && buyerName.trim().isNotEmpty) {
      payload['buyer_name'] = buyerName.trim();
    }
    if (profileStatus != null && profileStatus.trim().isNotEmpty) {
      payload['profile_status'] = profileStatus.trim();
    }
    if (payload.isEmpty) return;

    await _apiClient.patch(
      '/buyers/me',
      requiresAuth: true,
      data: payload,
    );
  }

  AuthSession _parseSession(Map<String, dynamic> response) {
    try {
      return AuthSession.fromEnvelopeJson(response);
    } on FormatException {
      throw ApiException(
        type: ApiErrorType.unknown,
        userMessageAr: AppStrings.tr('استجابة المصادقة من الخادم غير مكتملة.'),
      );
    }
  }
}
