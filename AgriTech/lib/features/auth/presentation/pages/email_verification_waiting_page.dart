import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Waiting screen displayed immediately after email sign-up.
///
/// Polls `GET /api/v1/auth/me` every 4 seconds and automatically navigates
/// to the user's home screen the moment `email_verified_at` becomes non-null
/// (either by clicking the verification link in their email or entering the
/// 6-digit code right on this screen).
class EmailVerificationWaitingPage extends StatefulWidget {
  const EmailVerificationWaitingPage({super.key});

  @override
  State<EmailVerificationWaitingPage> createState() =>
      _EmailVerificationWaitingPageState();
}

class _EmailVerificationWaitingPageState
    extends State<EmailVerificationWaitingPage> {
  final _codeCtrl = TextEditingController();
  Timer? _pollTimer;
  Timer? _cooldownTimer;
  bool _isChecking = false;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _navigated = false;
  int _resendCooldown = 0;
  String? _errorMsg;
  String? _infoMsg;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkVerificationStatus(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 30);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  void _goHome() {
    if (_navigated || !mounted) return;
    _navigated = true;
    _pollTimer?.cancel();
    final appState = AppStateScope.of(context);
    final role = appState.currentUser?.role ?? appState.activeRole;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم تأكيد بريدك الإلكتروني بنجاح! مرحباً بك في AgriTech'),
          backgroundColor: AppColors.primaryContainer,
          behavior: SnackBarBehavior.floating,
        ),
      );
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.homeRouteForRole(role),
      (route) => false,
    );
  }

  Future<void> _checkVerificationStatus({bool silent = false}) async {
    if (_isChecking || _navigated || !mounted) return;
    final appState = AppStateScope.of(context);
    if (appState.currentUser == null) return;

    if (!silent) {
      setState(() {
        _isChecking = true;
        _errorMsg = null;
      });
    } else {
      _isChecking = true;
    }

    try {
      final refreshed = await appState.refreshCurrentUser();
      if (!mounted) return;
      if (refreshed?.isEmailVerified == true) {
        _goHome();
        return;
      }
      if (!silent) {
        setState(() {
          _infoMsg =
              'لم يتم تأكيد البريد الإلكتروني بعد. افتح الرسالة في بريدك أو أدخل الرمز المكون من 6 أرقام.';
        });
      }
    } catch (_) {
      if (!silent && mounted) {
        setState(() {
          _errorMsg = 'تعذر التحقق من الخادم حالياً. تأكد من اتصالك بالإنترنت.';
        });
      }
    } finally {
      _isChecking = false;
      if (!silent && mounted) setState(() {});
    }
  }

  Future<void> _verifyWithCode() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() {
        _errorMsg = 'يرجى إدخال رمز التحقق المكون من 6 أرقام.';
      });
      return;
    }

    final appState = AppStateScope.of(context);
    setState(() {
      _isVerifying = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      final updated = await appState.verifyEmailCode(code: code);
      if (!mounted) return;
      if (updated.isEmailVerified) {
        _goHome();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.userMessageAr);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMsg = 'الرمز غير صحيح أو منتهي الصلاحية.');
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resendEmail() async {
    if (_isResending || _resendCooldown > 0) return;
    final appState = AppStateScope.of(context);
    setState(() {
      _isResending = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await appState.sendEmailVerificationCode();
      if (!mounted) return;
      setState(() {
        _infoMsg = 'تم إعادة إرسال رسالة التأكيد إلى ${appState.userEmail}';
      });
      _startCooldown();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.userMessageAr);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMsg = 'تعذر إعادة إرسال رسالة التأكيد حالياً.');
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  Future<void> _handleLogout() async {
    _pollTimer?.cancel();
    await AppStateScope.of(context).logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final inputFillColor = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLow;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AgriTechAuthHeader(
              title: 'تأكيد البريد الإلكتروني',
              subtitle:
                  'تم إرسال رسالة تأكيد إلى بريدك الإلكتروني. سيتم نقلك تلقائياً للرئيسية فور التأكيد.',
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primaryContainer.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(
                          width: 34,
                          height: 34,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'بانتظار تأكيد بريدك الإلكتروني...',
                          style: AppTextStyles.labelLg.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          appState.userEmail,
                          textDirection: TextDirection.ltr,
                          style: AppTextStyles.bodyMd.copyWith(
                            color: AppColors.primaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'اضغط على رابط التأكيد داخل الرسالة، أو أدخل الرمز المكون من 6 أرقام بالأسفل.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySm.copyWith(color: subColor),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'رمز التحقق (6 أرقام)',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('verify_email_code_field'),
                    controller: _codeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineSm.copyWith(
                      color: textColor,
                      letterSpacing: 6,
                    ),
                    decoration: InputDecoration(
                      fillColor: inputFillColor,
                      hintText: '123456',
                      counterText: '',
                    ),
                  ),

                  if (_errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _errorMsg!,
                      style: AppTextStyles.bodySm.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_infoMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _infoMsg!,
                      style: AppTextStyles.bodySm.copyWith(
                        color: AppColors.primaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  ElevatedButton.icon(
                    key: const Key('verify_email_submit_button'),
                    onPressed: _isVerifying ? null : _verifyWithCode,
                    icon: const Icon(Icons.mark_email_read_outlined, size: 20),
                    label: Text(
                      _isVerifying ? 'جاري التحقق...' : 'تأكيد الرمز',
                    ),
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('verify_email_resend_button'),
                          onPressed: (_isResending || _resendCooldown > 0)
                              ? null
                              : _resendEmail,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(
                            _resendCooldown > 0
                                ? 'إعادة الإرسال ($_resendCooldownث)'
                                : (_isResending ? 'جاري الإرسال...' : 'إعادة إرسال'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('verify_email_check_now_button'),
                          onPressed: _isChecking
                              ? null
                              : () => _checkVerificationStatus(silent: false),
                          icon: const Icon(Icons.sync, size: 18),
                          label: const Text('تحقق الآن'),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  TextButton.icon(
                    onPressed: _handleLogout,
                    icon: const Icon(Icons.logout, size: 18, color: AppColors.error),
                    label: Text(
                      'العودة إلى تسجيل الدخول',
                      style: AppTextStyles.labelMd.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
