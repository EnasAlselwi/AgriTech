import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction for secure persistence of the Laravel Sanctum Bearer token.
///
/// Only Laravel Sanctum access tokens are persisted here — Firebase ID tokens
/// are short-lived verification credentials and are never stored permanently.
abstract class TokenStorage {
  Future<void> saveToken(String token);
  Future<String?> readToken();
  Future<void> deleteToken();
}

/// Production secure storage backed by Android Keystore / iOS Keychain.
class FlutterSecureTokenStorage implements TokenStorage {
  FlutterSecureTokenStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              encryptedSharedPreferences: true,
              resetOnError: true,
            ),
          );

  static const String _sanctumTokenKey = 'agritech_sanctum_access_token';

  final FlutterSecureStorage _storage;

  @override
  Future<void> saveToken(String token) async {
    await _storage.write(key: _sanctumTokenKey, value: token);
  }

  @override
  Future<String?> readToken() async {
    try {
      final value = await _storage.read(key: _sanctumTokenKey);
      if (value == null || value.trim().isEmpty) {
        return null;
      }
      return value.trim();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    try {
      await _storage.delete(key: _sanctumTokenKey);
    } catch (_) {}
  }
}

/// In-memory token storage for automated unit and widget tests.
class InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> saveToken(String token) async {
    _token = token;
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> deleteToken() async {
    _token = null;
  }
}
