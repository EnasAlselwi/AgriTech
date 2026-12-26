import 'dart:async';

import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/errors/api_exception.dart';
import '../storage/secure_token_storage.dart';
import '../../core/localization/app_strings.dart';

/// Centralized HTTP client for the AgriTech Laravel REST API (`/api/v1`).
///
/// Handles:
/// - Configurable base URL ([ApiConfig.baseUrl])
/// - Connect/send/receive timeouts
/// - Automatic Sanctum `Authorization: Bearer <token>` injection
/// - Global `401 Unauthorized` session expiration callback
/// - Consistent mapping of Dio/HTTP errors into [ApiException]
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    String? baseUrl,
    Dio? dio,
    FutureOr<void> Function()? onUnauthorized,
    List<String>? fallbackBaseUrls,
  }) : _tokenStorage = tokenStorage,
       _onUnauthorized = onUnauthorized,
       _fallbackBaseUrls = fallbackBaseUrls ??
           (baseUrl == null && dio == null
               ? ApiConfig.fallbackBaseUrls
               : const []),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl ?? ApiConfig.baseUrl,
               connectTimeout: ApiConfig.connectTimeout,
               receiveTimeout: ApiConfig.receiveTimeout,
               sendTimeout: ApiConfig.sendTimeout,
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final requiresAuth = options.extra['requiresAuth'] != false;
          if (requiresAuth) {
            final token = await _tokenStorage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final requiresAuth =
              error.requestOptions.extra['requiresAuth'] != false;
          final skipUnauthorizedCallback =
              error.requestOptions.extra['skipUnauthorizedCallback'] == true;
          if (requiresAuth &&
              !skipUnauthorizedCallback &&
              error.response?.statusCode == 401) {
            await _tokenStorage.deleteToken();
            await _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final Dio _dio;
  final List<String> _fallbackBaseUrls;
  FutureOr<void> Function()? _onUnauthorized;

  Dio get dio => _dio;
  String get baseUrl => _dio.options.baseUrl;

  String resolveMediaUrl(String? path) {
    final trimmed = path?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final uri = Uri.tryParse(_dio.options.baseUrl);
    if (uri == null || !uri.hasScheme || uri.authority.isEmpty) {
      return trimmed;
    }
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '${uri.scheme}://${uri.authority}$normalizedPath';
  }

  void setUnauthorizedHandler(FutureOr<void> Function()? handler) {
    _onUnauthorized = handler;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    return _sendWithFallback(
      () => _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: _requestOptions(requiresAuth, skipUnauthorizedCallback),
      ),
    );
  }

  Future<String> getText(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
  }) async {
    final opts = _requestOptions(requiresAuth, false).copyWith(
      responseType: ResponseType.plain,
      headers: {'Accept': 'text/csv, text/plain, */*'},
    );
    final response = await _dio.get<String>(
      path,
      queryParameters: queryParameters,
      options: opts,
    );
    return response.data ?? '';
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
    Map<String, dynamic>? headers,
  }) async {
    return _sendWithFallback(
      () => _dio.post<dynamic>(
        path,
        data: data,
        options: _requestOptions(
          requiresAuth,
          skipUnauthorizedCallback,
          headers: headers,
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required FormData Function() buildFormData,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    return _sendWithFallback(
      () => _dio.post<dynamic>(
        path,
        data: buildFormData(),
        options: _requestOptions(
          requiresAuth,
          skipUnauthorizedCallback,
          contentType: 'multipart/form-data',
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    return _sendWithFallback(
      () => _dio.patch<dynamic>(
        path,
        data: data,
        options: _requestOptions(requiresAuth, skipUnauthorizedCallback),
      ),
    );
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    return _sendWithFallback(
      () => _dio.put<dynamic>(
        path,
        data: data,
        options: _requestOptions(requiresAuth, skipUnauthorizedCallback),
      ),
    );
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    return _sendWithFallback(
      () => _dio.delete<dynamic>(
        path,
        data: data,
        options: _requestOptions(requiresAuth, skipUnauthorizedCallback),
      ),
    );
  }

  Options _requestOptions(
    bool requiresAuth,
    bool skipUnauthorizedCallback, {
    String? contentType,
    Map<String, dynamic>? headers,
  }) {
    return Options(
      contentType: contentType,
      headers: headers,
      extra: {
        'requiresAuth': requiresAuth,
        'skipUnauthorizedCallback': skipUnauthorizedCallback,
      },
    );
  }

  Future<Map<String, dynamic>> _sendWithFallback(
    Future<Response<dynamic>> Function() send,
  ) async {
    try {
      return _ensureMapResponse(await send());
    } on DioException catch (e) {
      if (_shouldTryFallback(e)) {
        final originalBaseUrl = _dio.options.baseUrl;
        for (final candidate in _fallbackBaseUrls) {
          if (candidate == originalBaseUrl) continue;
          try {
            _dio.options.baseUrl = candidate;
            return _ensureMapResponse(await send());
          } on DioException catch (fallbackError) {
            if (!_shouldTryFallback(fallbackError)) {
              // Server responded (e.g. 401/422): keep working candidate URL.
              throw _mapDioException(fallbackError);
            }
          }
        }
        _dio.options.baseUrl = originalBaseUrl;
      }
      throw _mapDioException(e);
    }
  }

  bool _shouldTryFallback(DioException e) {
    if (_fallbackBaseUrls.isEmpty) return false;
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout;
  }

  Map<String, dynamic> _ensureMapResponse(Response<dynamic> response) {
    final body = response.data;
    if (body is Map<String, dynamic>) {
      return body;
    }
    if (body is Map) {
      return Map<String, dynamic>.from(body);
    }
    throw ApiException(
      type: ApiErrorType.unknown,
      statusCode: response.statusCode,
      userMessageAr: AppStrings.tr('تنسيق الاستجابة الواردة من الخادم غير صالح.'),
    );
  }

  ApiException _mapDioException(DioException e) {
    final targetHost = _formatTargetHost(e.requestOptions);
    final rawDetail = '${e.error ?? ''} ${e.message ?? ''}'.toLowerCase();

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return ApiException(
          type: ApiErrorType.timeout,
          serverMessage: 'Connection timed out reaching $targetHost.',
          userMessageAr:
              AppStrings.tr('انتهت مهلة الاتصال بالخادم ($targetHost). تأكد من أن الهاتف والكمبيوتر على نفس الشبكة وأن المنفذ مفتوح في جدار الحماية.'),
        );
      case DioExceptionType.sendTimeout:
        return ApiException(
          type: ApiErrorType.timeout,
          serverMessage: 'Send timeout while posting to $targetHost.',
          userMessageAr:
              AppStrings.tr('انتهت مهلة إرسال البيانات إلى الخادم ($targetHost). يرجى التحقق من جودة الشبكة والمحاولة مرة أخرى.'),
        );
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          type: ApiErrorType.timeout,
          serverMessage: 'Response timed out from $targetHost.',
          userMessageAr:
              AppStrings.tr('انتهت مهلة انتظار استجابة الخادم ($targetHost). قد يكون الخادم مشغولاً، حاول مجدداً.'),
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return _classifySocketOrNetworkError(rawDetail, targetHost);
      case DioExceptionType.badCertificate:
        return ApiException(
          type: ApiErrorType.network,
          serverMessage: 'Invalid TLS certificate from $targetHost.',
          userMessageAr: AppStrings.tr('شهادة الأمان الخاصة بالخادم ($targetHost) غير صالحة.'),
        );
      case DioExceptionType.cancel:
        return ApiException(
          type: ApiErrorType.cancelled,
          userMessageAr: AppStrings.tr('تم إلغاء الطلب.'),
        );
      case DioExceptionType.badResponse:
        return ApiException.fromHttpResponse(
          statusCode: e.response?.statusCode,
          data: e.response?.data,
        );
    }
  }

  ApiException _classifySocketOrNetworkError(
    String rawDetail,
    String targetHost,
  ) {
    if (rawDetail.contains('formatexception') ||
        rawDetail.contains('unexpected character')) {
      return ApiException(
        type: ApiErrorType.serverError,
        serverMessage: 'Malformed non-JSON response received from $targetHost.',
        userMessageAr:
            AppStrings.tr('استجابة الخادم ($targetHost) غير صالحة وليست بصيغة JSON. يرجى مراجعة سجلات الخادم.'),
      );
    }
    if (rawDetail.contains('connection refused') ||
        rawDetail.contains('errno = 111') ||
        rawDetail.contains('errno = 61')) {
      return ApiException(
        type: ApiErrorType.network,
        serverMessage: 'Connection refused by $targetHost.',
        userMessageAr:
            AppStrings.tr('تم رفض الاتصال من الخادم ($targetHost). تأكد من تشغيل خادم Laravel على المنفذ الصحيح وعدم حظره بجدار الحماية.'),
      );
    }
    if (rawDetail.contains('failed host lookup') ||
        rawDetail.contains('nodename') ||
        rawDetail.contains('no address associated')) {
      return ApiException(
        type: ApiErrorType.network,
        serverMessage: 'DNS lookup failed for $targetHost.',
        userMessageAr:
            AppStrings.tr('تعذر ترجمة اسم مضيف الخادم DNS ($targetHost). تحقق من رابط API واتصال الشبكة.'),
      );
    }
    if (rawDetail.contains('network is unreachable') ||
        rawDetail.contains('no route to host') ||
        rawDetail.contains('errno = 101') ||
        rawDetail.contains('errno = 113') ||
        rawDetail.contains('errno = 51')) {
      return ApiException(
        type: ApiErrorType.network,
        serverMessage: 'Network unreachable for $targetHost.',
        userMessageAr:
            AppStrings.tr('لا توجد شبكة متاحة للوصول إلى الخادم ($targetHost). يرجى تفعيل Wi-Fi والتأكد من الاتصال بنفس شبكة الكمبيوتر.'),
      );
    }
    return ApiException(
      type: ApiErrorType.network,
      serverMessage: 'Network connection failed reaching $targetHost.',
      userMessageAr:
          AppStrings.tr('تعذر الاتصال بالخادم ($targetHost). تأكد من تشغيل الخادم واتصالك بنفس الشبكة.'),
    );
  }

  String _formatTargetHost(RequestOptions options) {
    final uri = options.uri;
    if (uri.hasAuthority && uri.authority.isNotEmpty) {
      return '${uri.scheme}://${uri.authority}';
    }
    return options.baseUrl;
  }
}
