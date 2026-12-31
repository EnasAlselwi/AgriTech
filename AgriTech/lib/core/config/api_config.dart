import 'package:flutter/foundation.dart';

/// Centralized API configuration for connecting Flutter to the Laravel backend.
///
/// Base URL resolution order:
/// 1. `--dart-define=API_BASE_URL=https://<HOST>/api/v1` (explicit override).
/// 2. Release builds (`kReleaseMode`): production Railway HTTPS backend
///    (`https://agritech-production-0e5a1363.up.railway.app/api/v1`, no LAN fallbacks).
/// 3. Debug/profile local development defaults:
///    - Android: `http://192.168.8.161:8000/api/v1` -> `http://127.0.0.1:8000/api/v1` -> `http://10.0.2.2:8000/api/v1`
///    - Windows / Desktop / iOS Simulator / Web: `http://127.0.0.1:8000/api/v1`
abstract final class ApiConfig {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String productionBaseUrl =
      'https://agritech-production-0e5a1363.up.railway.app/api/v1';
  static const String localNetworkDefaultUrl =
      'http://192.168.8.161:8000/api/v1';
  static const String androidEmulatorDefaultUrl = 'http://10.0.2.2:8000/api/v1';
  static const String localHostDefaultUrl = 'http://127.0.0.1:8000/api/v1';

  static String get baseUrl {
    final trimmed = _configuredBaseUrl.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }

    if (kReleaseMode) {
      return productionBaseUrl;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return localNetworkDefaultUrl;
    }

    return localHostDefaultUrl;
  }

  static List<String> get fallbackBaseUrls {
    if (_configuredBaseUrl.trim().isNotEmpty || kReleaseMode) {
      return const [];
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Try localhost (adb reverse over USB) before emulator-only 10.0.2.2
      // so physical Android devices recover quickly when LAN Wi-Fi is unavailable.
      return const [localHostDefaultUrl, androidEmulatorDefaultUrl];
    }

    return const [];
  }

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 15);

  // OpenAPI v2.0.0 Authentication endpoints (relative to /api/v1)
  static const String authLoginPath = '/auth/login';
  static const String authRegisterPath = '/auth/register';
  static const String authSocialPath = '/auth/social';
  static const String authGooglePath = '/auth/google';
  static const String authLogoutPath = '/auth/logout';
  static const String authMePath = '/auth/me';
}
