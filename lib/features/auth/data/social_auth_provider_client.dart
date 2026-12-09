import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/errors/api_exception.dart';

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
      throw const ApiException(
        type: ApiErrorType.firebaseNotConfigured,
        userMessageAr:
            'لم يتم تهيئة Firebase في التطبيق بعد. يرجى إضافة ملف google-services.json وتفعيل مزودي Google وFacebook في Firebase Console.',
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
        throw const ApiException(
          type: ApiErrorType.cancelled,
          userMessageAr: 'تم إلغاء تسجيل الدخول عبر Google.',
        );
      }

      final googleAuth = await googleAccount.authentication;
      if ((googleAuth.idToken == null || googleAuth.idToken!.isEmpty) &&
          (googleAuth.accessToken == null || googleAuth.accessToken!.isEmpty)) {
        throw const ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              'تعذر الحصول على بيانات التحقق من Google. تأكد من إعداد SHA-1 وملف google-services.json بشكل صحيح.',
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
        throw const ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              'تعذر استخراج رمز التحقق من Firebase. يرجى المحاولة مرة أخرى.',
        );
      }
      return idToken;
    } on ApiException {
      rethrow;
    } on fb.FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e, providerLabel: 'Google');
    } on PlatformException catch (e) {
      throw _mapPlatformException(e, providerLabel: 'Google');
    } catch (_) {
      throw const ApiException(
        type: ApiErrorType.providerError,
        userMessageAr:
            'تعذر إكمال تسجيل الدخول عبر Google. يرجى التحقق من الاتصال والإعدادات والمحاولة لاحقاً.',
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
          throw const ApiException(
            type: ApiErrorType.cancelled,
            userMessageAr: 'تم إلغاء تسجيل الدخول عبر Facebook.',
          );
        case LoginStatus.failed:
          final msg = (loginResult.message ?? '').toLowerCase();
          if (msg.contains('permission') || msg.contains('denied')) {
            throw const ApiException(
              type: ApiErrorType.forbidden,
              userMessageAr:
                  'تم رفض صلاحيات Facebook المطلوبة (مثل البريد الإلكتروني). يرجى الموافقة على الصلاحيات للمتابعة.',
            );
          }
          if (msg.contains('app id') ||
              msg.contains('client token') ||
              msg.contains('facebooksdk') ||
              msg.contains('not initialized') ||
              msg.contains('autoinit')) {
            throw const ApiException(
              type: ApiErrorType.firebaseNotConfigured,
              userMessageAr:
                  'إعدادات تطبيق Facebook (App ID / Client Token) غير مكتملة في إعدادات Android.',
            );
          }
          throw const ApiException(
            type: ApiErrorType.providerError,
            userMessageAr:
                'تعذر تسجيل الدخول عبر Facebook. تأكد من صلاحية إعدادات Meta Developer Console والمحاولة مجدداً.',
          );
        case LoginStatus.operationInProgress:
          throw const ApiException(
            type: ApiErrorType.providerError,
            userMessageAr:
                'عملية تسجيل الدخول عبر Facebook قيد التنفيذ بالفعل.',
          );
        case LoginStatus.success:
          break;
      }

      final accessToken = loginResult.accessToken;
      if (accessToken == null || accessToken.tokenString.trim().isEmpty) {
        throw const ApiException(
          type: ApiErrorType.providerError,
          userMessageAr: 'لم يتم استلام رمز وصول صالح من Facebook.',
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
        throw const ApiException(
          type: ApiErrorType.providerError,
          userMessageAr:
              'تعذر استخراج رمز التحقق من Firebase بعد تسجيل الدخول عبر Facebook.',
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
      throw const ApiException(
        type: ApiErrorType.providerError,
        userMessageAr:
            'تعذر إكمال تسجيل الدخول عبر Facebook. يرجى المحاولة مرة أخرى لاحقاً.',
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
        return const ApiException(
          type: ApiErrorType.conflict,
          userMessageAr:
              'يوجد حساب مسجل مسبقاً بنفس البريد الإلكتروني بطريقة دخول مختلفة. يرجى تسجيل الدخول بالطريقة السابقة.',
        );
      case 'network-request-failed':
        return const ApiException(
          type: ApiErrorType.network,
          userMessageAr:
              'تعذر الاتصال بخدمة المصادقة. يرجى التحقق من اتصال الإنترنت.',
        );
      case 'operation-not-allowed':
        return ApiException(
          type: ApiErrorType.firebaseNotConfigured,
          userMessageAr:
              'تسجيل الدخول عبر $providerLabel غير مفعل حالياً في Firebase Console.',
        );
      case 'user-disabled':
        return const ApiException(
          type: ApiErrorType.forbidden,
          userMessageAr: 'تم تعطيل هذا الحساب. يرجى التواصل مع الدعم الفني.',
        );
      default:
        return ApiException(
          type: ApiErrorType.providerError,
          serverMessage: e.message,
          userMessageAr:
              'تعذر إكمال المصادقة عبر $providerLabel. يرجى المحاولة مرة أخرى.',
        );
    }
  }

  ApiException _mapPlatformException(
    PlatformException e, {
    required String providerLabel,
  }) {
    final code = e.code.toLowerCase();
    final msg = (e.message ?? '').toLowerCase();
    if (code.contains('cancel') || msg.contains('cancel')) {
      return ApiException(
        type: ApiErrorType.cancelled,
        userMessageAr: 'تم إلغاء تسجيل الدخول عبر $providerLabel.',
      );
    }
    if (code.contains('network') || msg.contains('network')) {
      return const ApiException(
        type: ApiErrorType.network,
        userMessageAr:
            'فشل الاتصال بالشبكة أثناء تسجيل الدخول. يرجى التحقق من الإنترنت.',
      );
    }
    if (msg.contains('10:') ||
        msg.contains('developer_error') ||
        msg.contains('missing') ||
        msg.contains('not configured') ||
        msg.contains('not initialized') ||
        msg.contains('facebooksdk')) {
      return ApiException(
        type: ApiErrorType.firebaseNotConfigured,
        serverMessage: e.message,
        userMessageAr:
            'إعدادات $providerLabel أو Firebase غير مكتملة على هذا الجهاز (تحقق من SHA-1 وgoogle-services.json أو إعدادات Meta).',
      );
    }
    return ApiException(
      type: ApiErrorType.providerError,
      serverMessage: e.message,
      userMessageAr:
          'حدث خطأ تقني أثناء تسجيل الدخول عبر $providerLabel. يرجى المحاولة لاحقاً.',
    );
  }
}
