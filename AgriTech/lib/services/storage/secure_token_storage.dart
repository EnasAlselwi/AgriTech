import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstract storage contract for persisting the Laravel Sanctum access token.
///
/// IMPORTANT: Store ONLY the Laravel Sanctum Bearer token here — never store a
/// Firebase ID token as a permanent application credential.
abstract class TokenStorage {
  Future<void> saveToken(String token);
  Future<String?> readToken();
  Future<void> deleteToken();
  Future<bool> hasToken();
}

/// Encrypted device storage backed by `flutter_secure_storage`.
class FlutterSecureTokenStorage implements TokenStorage {
  FlutterSecureTokenStorage({
    FlutterSecureStorage? storage,
    this.tokenKey = _defaultTokenKey,
  }) : _storage =
           storage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
           );

  static const String _defaultTokenKey = 'agritech_sanctum_access_token';

  final FlutterSecureStorage _storage;
  final String tokenKey;

  @override
  Future<void> saveToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      await deleteToken();
      return;
    }
    await _storage.write(key: tokenKey, value: trimmed);
  }

  @override
  Future<String?> readToken() async {
    final value = await _storage.read(key: tokenKey);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value;
  }

  @override
  Future<void> deleteToken() async {
    await _storage.delete(key: tokenKey);
  }

  @override
  Future<bool> hasToken() async {
    final token = await readToken();
    return token != null && token.isNotEmpty;
  }
}

/// In-memory [TokenStorage] implementation intended for automated unit/widget tests.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this._token]);

  String? _token;

  @override
  Future<void> saveToken(String token) async {
    final trimmed = token.trim();
    _token = trimmed.isEmpty ? null : trimmed;
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> deleteToken() async {
    _token = null;
  }

  @override
  Future<bool> hasToken() async => _token != null && _token!.isNotEmpty;
}
