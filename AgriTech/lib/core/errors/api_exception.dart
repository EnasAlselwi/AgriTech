import '../localization/app_strings.dart';

enum ApiErrorType {
  network,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  validation,
  conflict,
  serverError,
  serviceUnavailable,
  cancelled,
  firebaseNotConfigured,
  providerError,
  unknown,
}

/// Typed exception representing HTTP, Laravel validation, network, and social
/// authentication failures with clear Arabic user-facing messages.
class ApiException implements Exception {
  const ApiException({
    required this.type,
    required this.userMessageAr,
    this.statusCode,
    this.serverMessage,
    this.fieldErrors = const {},
  });

  final ApiErrorType type;
  final String userMessageAr;
  final int? statusCode;
  final String? serverMessage;
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => type == ApiErrorType.unauthorized;
  bool get isCancelled => type == ApiErrorType.cancelled;
  bool get isNetworkOrTimeout =>
      type == ApiErrorType.network || type == ApiErrorType.timeout;

  String localizedMessage(bool isArabic) => isArabic
      ? userMessageAr
      : (serverMessage != null && serverMessage!.trim().isNotEmpty
            ? serverMessage!
            : AppStrings('en').tx(userMessageAr));

  /// Returns the first validation error for [field] if present.
  String? firstFieldError(String field) {
    final list = fieldErrors[field];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  /// Parses Laravel error JSON payloads (`message`, `errors`) and HTTP status
  /// codes into a consistent [ApiException].
  factory ApiException.fromHttpResponse({
    required int? statusCode,
    dynamic data,
  }) {
    String? serverMessage;
    final parsedFieldErrors = <String, List<String>>{};

    if (data is Map) {
      final rawMsg = data['message'];
      if (rawMsg is String && rawMsg.trim().isNotEmpty) {
        serverMessage = rawMsg.trim();
      }
      final rawErrors = data['errors'];
      if (rawErrors is Map) {
        for (final entry in rawErrors.entries) {
          final key = entry.key.toString();
          final value = entry.value;
          if (value is List) {
            parsedFieldErrors[key] = value.map((e) => e.toString()).toList();
          } else if (value is String) {
            parsedFieldErrors[key] = [value];
          }
        }
      }
    }

    switch (statusCode) {
      case 401:
        return ApiException(
          type: ApiErrorType.unauthorized,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr: _map401Message(serverMessage),
        );
      case 403:
        return ApiException(
          type: ApiErrorType.forbidden,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr: _map403Message(serverMessage),
        );
      case 404:
        return ApiException(
          type: ApiErrorType.notFound,
          statusCode: statusCode,
          serverMessage: serverMessage ?? 'HTTP 404: Endpoint or resource not found.',
          userMessageAr:
              AppStrings.tr('المسار أو العنصر المطلوب غير موجود على الخادم (HTTP 404). تحقق من إعدادات رابط API.'),
        );
      case 409:
        return ApiException(
          type: ApiErrorType.conflict,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr:
              AppStrings.tr('تعذر ربط هذا الحساب الاجتماعي لوجود تعارض مع حساب مسجل مسبقاً بنفس البريد الإلكتروني. يرجى تسجيل الدخول بالطريقة السابقة أو التواصل مع الدعم.'),
        );
      case 422:
        return ApiException(
          type: ApiErrorType.validation,
          statusCode: statusCode,
          serverMessage: serverMessage,
          fieldErrors: parsedFieldErrors,
          userMessageAr: _map422Message(parsedFieldErrors, serverMessage),
        );
      case 502:
        return ApiException(
          type: ApiErrorType.serverError,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr: (serverMessage ?? '').toLowerCase().contains('email') ||
                  (serverMessage ?? '').toLowerCase().contains('mail')
              ? AppStrings.tr('تعذر إرسال رسالة التأكيد عبر خادم البريد. يرجى التحقق من إعدادات SMTP أو المحاولة لاحقاً.')
              : AppStrings.tr('تعذر التواصل مع الخدمة الخارجية عبر الخادم (HTTP 502). يرجى المحاولة لاحقاً.'),
        );
      case 503:
        return ApiException(
          type: ApiErrorType.serviceUnavailable,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr:
              AppStrings.tr('خدمة تسجيل الدخول عبر الحسابات الاجتماعية غير مهيأة حالياً على الخادم. يرجى المحاولة لاحقاً أو استخدام البريد الإلكتروني وكلمة المرور.'),
        );
      default:
        if (statusCode != null && statusCode >= 500) {
          return ApiException(
            type: ApiErrorType.serverError,
            statusCode: statusCode,
            serverMessage: serverMessage ?? 'Server error (HTTP $statusCode).',
            userMessageAr:
                AppStrings.tr('حدث خطأ داخلي في الخادم (HTTP $statusCode). يرجى مراجعة سجلات الخادم والمحاولة لاحقاً.'),
          );
        }
        return ApiException(
          type: ApiErrorType.unknown,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr: AppStrings.tr(
            'حدث خطأ غير متوقع من الخادم (${statusCode ?? 'غير معروف'}). يرجى المحاولة مرة أخرى.',
          ),
        );
    }
  }

  static String _map401Message(String? serverMessage) {
    final lower = (serverMessage ?? '').toLowerCase();
    if (lower.contains('credentials') || lower.contains('password')) {
      return AppStrings.tr('البريد الإلكتروني أو كلمة المرور غير صحيحة.');
    }
    if (lower.contains('google') ||
        lower.contains('facebook') ||
        lower.contains('provider') ||
        lower.contains('firebase') ||
        lower.contains('token')) {
      return AppStrings.tr('تعذر التحقق من رمز المصادقة. يرجى إعادة تسجيل الدخول مرة أخرى.');
    }
    return AppStrings.tr('انتهت صلاحية الجلسة أو أن بيانات الدخول غير صالحة. يرجى تسجيل الدخول مجدداً.');
  }

  static String _map403Message(String? serverMessage) {
    final lower = (serverMessage ?? '').toLowerCase();
    if (lower.contains('suspended')) {
      return AppStrings.tr('تم إيقاف هذا الحساب مؤقتاً. يرجى التواصل مع إدارة النظام.');
    }
    if (lower.contains('deactivated')) {
      return AppStrings.tr('هذا الحساب غير مفعل حالياً. يرجى التواصل مع الدعم الفني.');
    }
    if (lower.contains('verified email') || lower.contains('email')) {
      return AppStrings.tr('يتطلب تسجيل الدخول الاجتماعي بريداً إلكترونياً موثقاً. يرجى توثيق بريدك الإلكتروني ومنح صلاحية البريد، أو التسجيل بالبريد وكلمة المرور.');
    }
    if (lower.contains('administrator')) {
      return AppStrings.tr(
        'تسجيل الدخول عبر الحسابات الاجتماعية غير مسموح به لحسابات مسؤولي النظام. يرجى استخدام البريد الإلكتروني وكلمة المرور.',
      );
    }
    if (lower.contains('web marketplace') ||
        lower.contains('for farmers only')) {
      return AppStrings.tr(
        'هذا الحساب مسجل كمشتري في منصة السوق الإلكترونية. تطبيق الجوال مخصص للمزارعين فقط.',
      );
    }
    if (lower.contains('buyer accounts only')) {
      return AppStrings.tr(
        'تسجيل الدخول عبر Facebook متاح لحسابات المشترين فقط.',
      );
    }
    if (lower.contains('buyer') ||
        lower.contains('farmer') ||
        lower.contains('admin') ||
        lower.contains('role')) {
      return AppStrings.tr(
        'نوع هذا الحساب غير مؤهل لتسجيل الدخول الاجتماعي من تطبيق الجوال. يرجى استخدام البريد الإلكتروني وكلمة المرور.',
      );
    }
    return AppStrings.tr('غير مصرح بإتمام هذه العملية لهذا الحساب.');
  }

  static String _map422Message(
    Map<String, List<String>> fieldErrors,
    String? serverMessage,
  ) {
    if (fieldErrors.containsKey('email')) {
      final msg = fieldErrors['email']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return AppStrings.tr('البريد الإلكتروني مستخدم بالفعل. يرجى استخدام بريد آخر أو تسجيل الدخول.');
      }
      if (msg.contains('credentials') || msg.contains('incorrect')) {
        return AppStrings.tr('البريد الإلكتروني أو كلمة المرور غير صحيحة.');
      }
      return AppStrings.tr('يرجى التحقق من صحة البريد الإلكتروني المدخل.');
    }
    if (fieldErrors.containsKey('username')) {
      final msg = fieldErrors['username']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return AppStrings.tr('اسم المستخدم محجوز مسبقاً. يرجى اختيار اسم مستخدم آخر.');
      }
      return AppStrings.tr('يرجى التحقق من صحة اسم المستخدم.');
    }
    if (fieldErrors.containsKey('phone')) {
      final msg = fieldErrors['phone']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return AppStrings.tr('رقم الهاتف مسجل بحساب آخر مسبقاً.');
      }
      return AppStrings.tr('يرجى التحقق من صحة رقم الهاتف المدخل.');
    }
    if (fieldErrors.containsKey('password')) {
      return AppStrings.tr('كلمة المرور غير مطابقة للشروط المطلوبة (8 أحرف على الأقل).');
    }
    if (fieldErrors.containsKey('provider') ||
        fieldErrors.containsKey('id_token')) {
      return AppStrings.tr('بيانات المصادقة الاجتماعية غير مكتملة أو غير مدعومة.');
    }
    if (fieldErrors.containsKey('code')) {
      return AppStrings.tr('يرجى إدخال رمز تحقق مكوّن من 6 أرقام.');
    }
    final lowerMsg = (serverMessage ?? '').toLowerCase();
    if (lowerMsg.contains('verification code has expired')) {
      return AppStrings.tr('انتهت صلاحية رمز التحقق. يرجى الضغط على «إعادة إرسال» للحصول على رمز جديد.');
    }
    if (lowerMsg.contains('invalid verification code')) {
      return AppStrings.tr('رمز التحقق غير صحيح. يرجى التأكد من الرمز المكون من 6 أرقام والمحاولة مرة أخرى.');
    }
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return AppStrings.tr('يرجى التحقق من البيانات المدخلة: $serverMessage');
    }
    return AppStrings.tr('يرجى مراجعة الحقول المدخلة والتأكد من صحتها.');
  }

  @override
  String toString() =>
      'ApiException(type: $type, statusCode: $statusCode, message: $userMessageAr)';
}
