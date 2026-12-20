import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../network/api_client.dart';

/// الوظيفة الأساسية: نموذج بيانات منظم لحمولة إشعار FCM القادمة من الخادم الخلفي.
/// المدخلات: كائن [RemoteMessage] أو خريطة البيانات الخام.
/// المخرجات: كائن يحمل نوع الإشعار والمعرّفات والعنوان والنص لسهولة التوجيه والعرض.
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

  /// تحويل [RemoteMessage] إلى نموذج موحّد متوافق مع مفاتيح `FcmNotificationDispatcher` في الباك إند.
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

/// الوظيفة الأساسية: معالج رسائل الخلفية لـ Firebase Cloud Messaging عند إغلاق التطبيق أو وجوده بالخلفية.
/// المدخلات: رسالة [RemoteMessage] الواردة من نظام Android.
/// المخرجات: تهيئة Firebase بأمان داخل معزول الخلفية دون رمي أخطاء غير معالجة.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('FCM background initialization skipped: $e');
  }
}

/// الوظيفة الأساسية: إدارة دورة حياة إشعارات Firebase Cloud Messaging في التطبيق.
/// تشمل طلب الإذن، جلب التوكن وتسجيله في `/api/v1/device-tokens`، تحديثه، إلغاء تفعيله عند الخروج،
/// ومعالجة رسائل المقدمة والنقر على الإشعار مع مقاومة كاملة للعمل بدون إنترنت.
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

  /// الوظيفة الأساسية: تهيئة مستمعي FCM وطلب إذن الإشعارات بأمان دون تعطيل التشغيل Offline.
  /// المدخلات: دوال رد نداء اختيارية لعرض رسائل المقدمة والتنقل عند النقر على الإشعار.
  /// المخرجات: لا يوجد (تُلتقط جميع أخطاء التهيئة وتُسجل في سجل التصحيح فقط).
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

      // طلب إذن الإشعارات لنظام Android 13+ وiOS
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      // إعادة تسجيل التوكن تلقائياً عند تدويره من Firebase طالما المستخدم مسجّل دخول
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        if (_isUserAuthenticated()) {
          unawaited(_postTokenToBackend(newToken));
        }
      });

      // استقبال الإشعارات أثناء وجود التطبيق في المقدمة
      _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
        if (onForegroundMessage != null) {
          onForegroundMessage(
            FcmNotificationPayload.fromRemoteMessage(message),
          );
        }
      });

      // معالجة النقر على إشعار عندما يكون التطبيق في الخلفية
      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (onNotificationOpened != null) {
          onNotificationOpened(
            FcmNotificationPayload.fromRemoteMessage(message),
          );
        }
      });

      // معالجة الإشعار الذي فتح التطبيق من حالة الإغلاق الكامل (Terminated)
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

  /// الوظيفة الأساسية: جلب توكن FCM الحالي للجهاز وإرساله إلى الخادم الخلفي عبر `POST /api/v1/device-tokens`.
  /// المدخلات: لا يوجد (يعتمد على حالة المصادقة الحالية).
  /// المخرجات: لا يوجد (تُحفظ أي أخطاء شبكة أو غياب خدمات Google بأمان دون تعطيل الدخول).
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

  /// الوظيفة الأساسية: تعطيل توكن FCM الحالي في الخادم عبر `DELETE /api/v1/device-tokens` قبل مسح الجلسة.
  /// المدخلات: لا يوجد.
  /// المخرجات: لا يوجد (داخل try/catch حتى لا يُحظر تسجيل الخروج عند انقطاع الإنترنت).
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

  /// الوظيفة الأساسية: إرسال الحمولة الفعلية لتوكن الجهاز إلى مسار `POST /api/v1/device-tokens`.
  /// المدخلات: نص [token].
  /// المخرجات: لا يوجد.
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

  /// تحديد اسم المنصة المتوافق مع قيود الباك إند (`android` أو `ios` أو `web`).
  String _resolvePlatform() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  /// إلغاء اشتراكات البث عند التخلص من الخدمة لمنع تسرب الذاكرة.
  void dispose() {
    unawaited(_tokenRefreshSub?.cancel());
    unawaited(_foregroundSub?.cancel());
    unawaited(_openedAppSub?.cancel());
    _tokenRefreshSub = null;
    _foregroundSub = null;
    _openedAppSub = null;
  }
}
