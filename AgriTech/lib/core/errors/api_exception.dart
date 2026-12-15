enum ApiErrorType {
  network,
  timeout,
  unauthorized,
  forbidden,
  validation,
  conflict,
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

  /// Returns an Arabic or English user-facing error message based on [isArabic].
  String localizedMessage(bool isArabic) {
    if (isArabic) return userMessageAr;
    if (serverMessage != null && serverMessage!.isNotEmpty) {
      return serverMessage!;
    }
    return switch (type) {
      ApiErrorType.network =>
        'Unable to connect to the server. Check your internet connection.',
      ApiErrorType.timeout => 'Request timed out. Please try again.',
      ApiErrorType.unauthorized =>
        'Invalid credentials or expired session. Please sign in again.',
      ApiErrorType.forbidden =>
        'You do not have permission to perform this action.',
      ApiErrorType.validation => 'Please review the entered fields.',
      ApiErrorType.conflict => 'A conflicting record already exists.',
      ApiErrorType.serviceUnavailable =>
        'Service is currently unavailable. Please try again later.',
      ApiErrorType.cancelled => 'Sign-in was cancelled.',
      ApiErrorType.firebaseNotConfigured =>
        'Social sign-in is not configured on this build.',
      ApiErrorType.providerError => 'Social authentication provider error.',
      ApiErrorType.unknown => 'An unexpected server error occurred.',
    };
  }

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
      case 409:
        return ApiException(
          type: ApiErrorType.conflict,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr:
              'تعذر ربط هذا الحساب الاجتماعي لوجود تعارض مع حساب مسجل مسبقاً بنفس البريد الإلكتروني. يرجى تسجيل الدخول بالطريقة السابقة أو التواصل مع الدعم.',
        );
      case 422:
        return ApiException(
          type: ApiErrorType.validation,
          statusCode: statusCode,
          serverMessage: serverMessage,
          fieldErrors: parsedFieldErrors,
          userMessageAr: _map422Message(parsedFieldErrors, serverMessage),
        );
      case 503:
        return ApiException(
          type: ApiErrorType.serviceUnavailable,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr:
              'خدمة تسجيل الدخول عبر الحسابات الاجتماعية غير مهيأة حالياً على الخادم. يرجى المحاولة لاحقاً أو استخدام البريد الإلكتروني وكلمة المرور.',
        );
      default:
        return ApiException(
          type: ApiErrorType.unknown,
          statusCode: statusCode,
          serverMessage: serverMessage,
          userMessageAr:
              'حدث خطأ غير متوقع من الخادم (${statusCode ?? 'غير معروف'}). يرجى المحاولة مرة أخرى.',
        );
    }
  }

  static String _map401Message(String? serverMessage) {
    final lower = (serverMessage ?? '').toLowerCase();
    if (lower.contains('credentials') || lower.contains('password')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (lower.contains('google') ||
        lower.contains('facebook') ||
        lower.contains('provider') ||
        lower.contains('firebase') ||
        lower.contains('token')) {
      return 'تعذر التحقق من رمز المصادقة. يرجى إعادة تسجيل الدخول مرة أخرى.';
    }
    return 'انتهت صلاحية الجلسة أو أن بيانات الدخول غير صالحة. يرجى تسجيل الدخول مجدداً.';
  }

  static String _map403Message(String? serverMessage) {
    final lower = (serverMessage ?? '').toLowerCase();
    if (lower.contains('suspended')) {
      return 'تم إيقاف هذا الحساب مؤقتاً. يرجى التواصل مع إدارة النظام.';
    }
    if (lower.contains('deactivated')) {
      return 'هذا الحساب غير مفعل حالياً. يرجى التواصل مع الدعم الفني.';
    }
    if (lower.contains('verified email') || lower.contains('email')) {
      return 'يتطلب تسجيل الدخول الاجتماعي بريداً إلكترونياً موثقاً. يرجى توثيق بريدك الإلكتروني ومنح صلاحية البريد، أو التسجيل بالبريد وكلمة المرور.';
    }
    if (lower.contains('buyer') ||
        lower.contains('farmer') ||
        lower.contains('admin') ||
        lower.contains('role')) {
      return 'تسجيل الدخول عبر Google وFacebook متاح لحسابات المشترين فقط. يرجى استخدام البريد الإلكتروني وكلمة المرور لحسابات المزارعين والمسؤولين.';
    }
    return 'غير مصرح بإتمام هذه العملية لهذا الحساب.';
  }

  static String _map422Message(
    Map<String, List<String>> fieldErrors,
    String? serverMessage,
  ) {
    if (fieldErrors.containsKey('email')) {
      final msg = fieldErrors['email']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return 'البريد الإلكتروني مستخدم بالفعل. يرجى استخدام بريد آخر أو تسجيل الدخول.';
      }
      if (msg.contains('credentials') || msg.contains('incorrect')) {
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
      }
      return 'يرجى التحقق من صحة البريد الإلكتروني المدخل.';
    }
    if (fieldErrors.containsKey('username')) {
      final msg = fieldErrors['username']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return 'اسم المستخدم محجوز مسبقاً. يرجى اختيار اسم مستخدم آخر.';
      }
      return 'يرجى التحقق من صحة اسم المستخدم.';
    }
    if (fieldErrors.containsKey('phone')) {
      final msg = fieldErrors['phone']!.first.toLowerCase();
      if (msg.contains('taken') || msg.contains('exists')) {
        return 'رقم الهاتف مسجل بحساب آخر مسبقاً.';
      }
      return 'يرجى التحقق من صحة رقم الهاتف المدخل.';
    }
    if (fieldErrors.containsKey('password')) {
      return 'كلمة المرور غير مطابقة للشروط المطلوبة (8 أحرف على الأقل).';
    }
    if (fieldErrors.containsKey('provider') ||
        fieldErrors.containsKey('id_token')) {
      return 'بيانات المصادقة الاجتماعية غير مكتملة أو غير مدعومة.';
    }
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return 'يرجى التحقق من البيانات المدخلة: $serverMessage';
    }
    return 'يرجى مراجعة الحقول المدخلة والتأكد من صحتها.';
  }

  @override
  String toString() =>
      'ApiException(type: $type, statusCode: $statusCode, message: $userMessageAr)';
}
