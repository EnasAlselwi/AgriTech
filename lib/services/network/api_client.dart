import 'dart:async';

import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/errors/api_exception.dart';
import '../storage/secure_token_storage.dart';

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
  }) : _tokenStorage = tokenStorage,
       _onUnauthorized = onUnauthorized,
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
  FutureOr<void> Function()? _onUnauthorized;

  Dio get dio => _dio;
  String get baseUrl => _dio.options.baseUrl;

  void setUnauthorizedHandler(FutureOr<void> Function()? handler) {
    _onUnauthorized = handler;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'skipUnauthorizedCallback': skipUnauthorizedCallback,
          },
        ),
      );
      return _ensureMapResponse(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'skipUnauthorizedCallback': skipUnauthorizedCallback,
          },
        ),
      );
      return _ensureMapResponse(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'skipUnauthorizedCallback': skipUnauthorizedCallback,
          },
        ),
      );
      return _ensureMapResponse(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? data,
    bool requiresAuth = true,
    bool skipUnauthorizedCallback = false,
  }) async {
    try {
      final response = await _dio.delete<dynamic>(
        path,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'skipUnauthorizedCallback': skipUnauthorizedCallback,
          },
        ),
      );
      return _ensureMapResponse(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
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
      userMessageAr: 'تنسيق الاستجابة الواردة من الخادم غير صالح.',
    );
  }

  ApiException _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          type: ApiErrorType.timeout,
          userMessageAr:
              'انتهت مهلة الاتصال بالخادم. يرجى التحقق من اتصال الإنترنت والمحاولة مرة أخرى.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          type: ApiErrorType.network,
          userMessageAr:
              'تعذر الاتصال بالخادم. تأكد من تشغيل الخادم واتصالك بالشبكة.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          type: ApiErrorType.network,
          userMessageAr: 'شهادة الأمان الخاصة بالخادم غير صالحة.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          type: ApiErrorType.cancelled,
          userMessageAr: 'تم إلغاء الطلب.',
        );
      case DioExceptionType.badResponse:
        return ApiException.fromHttpResponse(
          statusCode: e.response?.statusCode,
          data: e.response?.data,
        );
      case DioExceptionType.unknown:
        return const ApiException(
          type: ApiErrorType.network,
          userMessageAr:
              'تعذر إكمال الاتصال بالشبكة. يرجى المحاولة مرة أخرى لاحقاً.',
        );
    }
  }
}
