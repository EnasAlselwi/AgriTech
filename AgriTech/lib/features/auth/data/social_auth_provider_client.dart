import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/localization/app_strings.dart';

/// Abstraction over Firebase Google and Facebook identity providers.
///
/// Produces a fresh Firebase Authentication ID Token which MUST be exchanged
/// with the Laravel backend (`POST /api/v1/auth/social`) for a Sanctum access
/// token. Social profile fields from Google/Facebook are never trusted locally.
abstract class SocialIdentityClient {
  Future<String> signInWithGoogleAndGetIdToken();
  Future<String> signInWithFacebookAndGetIdToken();
  Future<void> signOut();
}

/// Production Firebase-backed social identity client using:
/// - `google_sign_in` + `firebase_auth` (`google.com`)
/// - `flutter_facebook_auth` + `firebase_auth` (`facebook.com`)
class FirebaseSocialIdentityClient implements SocialIdentityClient {
  FirebaseSocialIdentityClient({
    fb.FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    FacebookAuth? facebookAuth,
  }) : _firebaseAuthOverride = firebaseAuth,
       _googleSignIn =
           googleSignIn ?? GoogleSignIn(scopes: const ['email', 'profile']),
       _facebookAuth = facebookAuth ?? FacebookAuth.instance;

  final fb.FirebaseAuth? _firebaseAuthOverride;
  final GoogleSignIn _googleSignIn;
  final FacebookAuth _facebookAuth;

  fb.FirebaseAuth _requireFirebaseAuth() {
    if (_firebaseAuthOverride != null) {
      return _firebaseAuthOverride;
    }
    if (Firebase.apps.isEmpty) {
      throw ApiException(
        type: ApiErrorType.firebaseNotConfigured,
        userMessageAr:
            AppStrings.tr('لم يتم تهيئة Firebase في التطبيق بعد. يرجى إضافة ملف google-services.json وتفعيل مزودي Google وFacebook في Firebase Console.'),
      );
    }
    return fb.FirebaseAuth.instance;
  }

  @override
  Future<String> signInWithGoogleAndGetIdToken() async {
    final firebaseAuth = _requireFirebaseAuth();
    try {
      final googleAccount = await _googleSignIn.signIn();
      if (googleAccount == null) {
        throw ApiException(
          type: ApiErrorType.cancelled,
          userMessageAr: AppStrings.tr('تم إلغاء تسجيل الدخول عبر Google.'),
        );
      }

      final googleAuth = await googleAccount.authentication;
      if ((googleAuth.idToken == null || googleAuth.idToken!.isEmpty) &&
          (googleAuth.accessToken == null || googleAuth.accessToken!.isEmpty)) {
        throw ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              AppStrings.tr('تعذر الحصول على بيانات التحقق من Google. تأكد من إعداد SHA-1 وملف google-services.json بشكل صحيح.'),
        );
      }

      final credential = fb.GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await firebaseAuth.signInWithCredential(
        credential,
      );
      final idToken = await userCredential.user?.getIdToken(true);
      if (idToken == null || idToken.trim().isEmpty) {
        throw ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              AppStrings.tr('تعذر استخراج رمز التحقق من Firebase. يرجى المحاولة مرة أخرى.'),
        );
      }
      return idToken;
    } on ApiException {
      rethrow;
    } on fb.FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e, providerLabel: 'Google');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e, providerLabel: 'Google');
    } catch (e) {
      throw ApiException(
        type: ApiErrorType.providerError,
        serverMessage: e.runtimeType.toString(),
        userMessageAr:
            AppStrings.tr('تعذر إكمال تسجيل الدخول عبر Google. يرجى التحقق من الاتصال والإعدادات والمحاولة لاحقاً.'),
      );
    }
  }

  @override
  Future<String> signInWithFacebookAndGetIdToken() async {
    final firebaseAuth = _requireFirebaseAuth();
    try {
      final loginResult = await _facebookAuth.login(
        permissions: const ['email', 'public_profile'],
      );

      switch (loginResult.status) {
        case LoginStatus.cancelled:
          throw ApiException(
            type: ApiErrorType.cancelled,
            userMessageAr: AppStrings.tr('تم إلغاء تسجيل الدخول عبر Facebook.'),
          );
        case LoginStatus.failed:
          final msg = (loginResult.message ?? '').toLowerCase();
          if (msg.contains('permission') || msg.contains('denied')) {
            throw ApiException(
              type: ApiErrorType.forbidden,
              userMessageAr:
                  AppStrings.tr('تم رفض صلاحيات Facebook المطلوبة (مثل البريد الإلكتروني). يرجى الموافقة على الصلاحيات للمتابعة.'),
            );
          }
          if (msg.contains('app id') ||
              msg.contains('client token') ||
              msg.contains('facebooksdk') ||
              msg.contains('not initialized') ||
              msg.contains('autoinit')) {
            throw ApiException(
              type: ApiErrorType.firebaseNotConfigured,
              userMessageAr:
                  AppStrings.tr('إعدادات تطبيق Facebook (App ID / Client Token) غير مكتملة في إعدادات Android.'),
            );
          }
          throw ApiException(
            type: ApiErrorType.providerError,
            userMessageAr:
                AppStrings.tr('تعذر تسجيل الدخول عبر Facebook. تأكد من صلاحية إعدادات Meta Developer Console والمحاولة مجدداً.'),
          );
        case LoginStatus.operationInProgress:
          throw ApiException(
            type: ApiErrorType.providerError,
            userMessageAr:
                AppStrings.tr('عملية تسجيل الدخول عبر Facebook قيد التنفيذ بالفعل.'),
          );
        case LoginStatus.success:
          break;
      }

      final accessToken = loginResult.accessToken;
      if (accessToken == null || accessToken.tokenString.trim().isEmpty) {
        throw ApiException(
          type: ApiErrorType.providerError,
          userMessageAr: AppStrings.tr('لم يتم استلام رمز وصول صالح من Facebook.'),
        );
      }

      final credential = fb.FacebookAuthProvider.credential(
        accessToken.tokenString,
      );
      final userCredential = await firebaseAuth.signInWithCredential(
        credential,
      );
      final idToken = await userCredential.user?.getIdToken(true);
      if (idToken == null || idToken.trim().isEmpty) {
        throw ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              AppStrings.tr('تعذر استخراج رمز التحقق من Firebase بعد تسجيل الدخول عبر Facebook.'),
        );
      }
      return idToken;
    } on ApiException {
      rethrow;
    } on fb.FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e, providerLabel: 'Facebook');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e, providerLabel: 'Facebook');
    } catch (_) {
      throw ApiException(
        type: ApiErrorType.providerError,
        userMessageAr:
            AppStrings.tr('تعذر إكمال تسجيل الدخول عبر Facebook. يرجى المحاولة مرة أخرى لاحقاً.'),
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    try {
      await _facebookAuth.logOut();
    } catch (_) {}
    try {
      if (_firebaseAuthOverride != null) {
        await _firebaseAuthOverride.signOut();
      } else if (Firebase.apps.isNotEmpty) {
        await fb.FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
  }

  ApiException _mapFirebaseAuthException(
    fb.FirebaseAuthException e, {
    required String providerLabel,
  }) {
    switch (e.code) {
      case 'account-exists-with-different-credential':
        return ApiException(
          type: ApiErrorType.conflict,
          userMessageAr:
              AppStrings.tr('يوجد حساب مسجل مسبقاً بنفس البريد الإلكتروني بطريقة دخول مختلفة. يرجى تسجيل الدخول بالطريقة السابقة.'),
        );
      case 'network-request-failed':
        return ApiException(
          type: ApiErrorType.network,
          userMessageAr:
              AppStrings.tr('تعذر الاتصال بخدمة المصادقة. يرجى التحقق من اتصال الإنترنت.'),
        );
      case 'operation-not-allowed':
        return ApiException(
          type: ApiErrorType.firebaseNotConfigured,
          userMessageAr:
              AppStrings.tr('تسجيل الدخول عبر $providerLabel غير مفعل حالياً في Firebase Console.'),
        );
      case 'user-disabled':
        return ApiException(
          type: ApiErrorType.forbidden,
          userMessageAr: AppStrings.tr('تم تعطيل هذا الحساب. يرجى التواصل مع الدعم الفني.'),
        );
      default:
        return ApiException(
          type: ApiErrorType.providerError,
          serverMessage: e.message,
          userMessageAr:
              AppStrings.tr('تعذر إكمال المصادقة عبر $providerLabel. يرجى المحاولة مرة أخرى.'),
        );
    }
  }

  ApiException _mapPlatformException(
    PlatformException e, {
    required String providerLabel,
  }) {
    final code = e.code.toLowerCase();
    final msg = (e.message ?? '').toLowerCase();
    if (code.contains('cancel') || msg.contains('cancel') || msg.contains('12501')) {
      return ApiException(
        type: ApiErrorType.cancelled,
        userMessageAr: AppStrings.tr('تم إلغاء تسجيل الدخول عبر $providerLabel.'),
      );
    }
    if (code.contains('network') || msg.contains('network')) {
      return ApiException(
        type: ApiErrorType.network,
        userMessageAr:
            AppStrings.tr('فشل الاتصال بالشبكة أثناء تسجيل الدخول. يرجى التحقق من الإنترنت.'),
      );
    }
    if (msg.contains('10:') ||
        msg.contains('12500') ||
        msg.contains('developer_error') ||
        msg.contains('missing') ||
        msg.contains('not configured') ||
        msg.contains('not initialized') ||
        msg.contains('facebooksdk')) {
      return ApiException(
        type: ApiErrorType.firebaseNotConfigured,
        serverMessage: e.message,
        userMessageAr:
            AppStrings.tr('إعدادات $providerLabel أو Firebase غير مكتملة على هذا الجهاز (تحقق من SHA-1 وgoogle-services.json أو إعدادات Meta).'),
      );
    }
    return ApiException(
      type: ApiErrorType.providerError,
      serverMessage: e.message,
      userMessageAr:
          AppStrings.tr('حدث خطأ تقني أثناء تسجيل الدخول عبر $providerLabel. يرجى المحاولة لاحقاً.'),
    );
  }
}
