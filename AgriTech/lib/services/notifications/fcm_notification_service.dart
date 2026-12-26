import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../network/api_client.dart';

/// Structured payload for FCM notifications dispatched by Laravel's FcmNotificationDispatcher.
class FcmNotificationPayload {
  const FcmNotificationPayload({
    required this.title,
    required this.body,
    this.notificationType,
    this.notificationId,
    this.referenceId,
    this.reservationOrderId,
  });

  final String title;
  final String body;
  final String? notificationType;
  final int? notificationId;
  final int? referenceId;
  final int? reservationOrderId;

  factory FcmNotificationPayload.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    return FcmNotificationPayload(
      title: message.notification?.title ??
          (data['title']?.toString() ?? 'AgriTech'),
      body: message.notification?.body ?? (data['body']?.toString() ?? ''),
      notificationType:
          (data['notification_type'] ?? data['type'])?.toString(),
      notificationId: int.tryParse('${data['notification_id'] ?? ''}'),
      referenceId: int.tryParse('${data['reference_id'] ?? ''}'),
      reservationOrderId: int.tryParse('${data['reservation_order_id'] ?? ''}'),
    );
  }
}

/// Top-level background handler for Firebase Cloud Messaging.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('FCM background initialization skipped: $e');
  }
}

/// Manages Firebase Cloud Messaging lifecycle (permission, token registration,
/// token refresh, logout deactivation, foreground/background/terminated taps)
/// without blocking offline-first operation.
class FcmNotificationService {
  FcmNotificationService({
    required ApiClient apiClient,
    required bool Function() isUserAuthenticated,
  }) : _apiClient = apiClient,
       _isUserAuthenticated = isUserAuthenticated;

  final ApiClient _apiClient;
  final bool Function() _isUserAuthenticated;

  static const String _deviceTokensPath = '/device-tokens';

  bool _initialized = false;
  String? _currentToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  String? get currentToken => _currentToken;

  Future<void> initialize({
    void Function(FcmNotificationPayload payload)? onForegroundMessage,
    void Function(FcmNotificationPayload payload)? onNotificationOpened,
  }) async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        return;
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;

      final settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        if (_isUserAuthenticated()) {
          unawaited(_postTokenToBackend(newToken));
        }
      });

      _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
        if (onForegroundMessage != null) {
          onForegroundMessage(
            FcmNotificationPayload.fromRemoteMessage(message),
          );
        }
      });

      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (onNotificationOpened != null) {
          onNotificationOpened(
            FcmNotificationPayload.fromRemoteMessage(message),
          );
        }
      });

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null && onNotificationOpened != null) {
        onNotificationOpened(
          FcmNotificationPayload.fromRemoteMessage(initialMessage),
        );
      }
    } catch (e) {
      debugPrint('FCM initialization skipped or unavailable: $e');
    }
  }

  Future<void> registerCurrentDeviceToken() async {
    if (kIsWeb || !_isUserAuthenticated()) return;
    try {
      if (Firebase.apps.isEmpty) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return;
      _currentToken = token.trim();
      await _postTokenToBackend(_currentToken!);
    } catch (e) {
      debugPrint('FCM token registration skipped: $e');
    }
  }

  Future<void> deactivateCurrentDeviceToken() async {
    if (kIsWeb) return;
    try {
      String? token = _currentToken;
      if ((token == null || token.isEmpty) && Firebase.apps.isNotEmpty) {
        token = await FirebaseMessaging.instance.getToken();
      }
      if (token == null || token.trim().isEmpty) return;

      await _apiClient.delete(
        _deviceTokensPath,
        data: {'fcm_token': token.trim()},
        skipUnauthorizedCallback: true,
      );
      _currentToken = null;
    } catch (e) {
      debugPrint('FCM token deactivation skipped: $e');
    }
  }

  Future<void> _postTokenToBackend(String token) async {
    try {
      await _apiClient.post(
        _deviceTokensPath,
        data: {
          'fcm_token': token,
          'platform': _resolvePlatform(),
        },
        skipUnauthorizedCallback: true,
      );
    } catch (e) {
      debugPrint('FCM token upload skipped: $e');
    }
  }

  String _resolvePlatform() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  void dispose() {
    unawaited(_tokenRefreshSub?.cancel());
    unawaited(_foregroundSub?.cancel());
    unawaited(_openedAppSub?.cancel());
    _tokenRefreshSub = null;
    _foregroundSub = null;
    _openedAppSub = null;
  }
}
