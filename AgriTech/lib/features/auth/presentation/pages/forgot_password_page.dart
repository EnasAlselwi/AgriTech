import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 3: Forgot Password (`استعادة كلمة المرور`) — Faithful implementation of `agritech_11`.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _codeSent = false;
  bool _isSubmitting = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSendResetLink() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      await AppStateScope.of(context).forgotPassword(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _codeSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.tr('تم إرسال رمز إعادة التعيين إلى ${_emailController.text.trim()} (راجع بريدك أو سجل الخادم المحلي)'),
            style: AppTextStyles.bodyMd.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.primaryContainer,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.userMessageAr), backgroundColor: AppColors.error),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.tr('تعذر إرسال الرمز، يرجى المحاولة لاحقاً.')),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleResetPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      await AppStateScope.of(context).resetPassword(
        email: _emailController.text.trim(),
        code: _codeController.text.trim(),
        password: _passwordController.text,
        passwordConfirmation: _confirmPasswordController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.tr('تم تحديث كلمة المرور بنجاح. يمكنك تسجيل الدخول الآن.')),
          backgroundColor: AppColors.primaryContainer,
        ),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.userMessageAr), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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

    final strings = AppStrings.of(context);
    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechAuthHeader(
              title: strings.isAr ? 'استعادة كلمة المرور' : 'Reset Password',
              subtitle: strings.isAr
                  ? 'أدخل بريدك الإلكتروني المسجل لإعادة تعيين كلمة المرور.'
                  : 'Enter your registered email address to reset your password.',
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.emailLabel,
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('forgot_email_field'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: 'example@agritech.com',
                        hintTextDirection: TextDirection.ltr,
                        suffixIcon: const Icon(
                          Icons.alternate_email,
                          size: 20,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty || !text.contains('@')) {
                          return AppStrings.tr('يرجى إدخال بريد إلكتروني صحيح');
                        }
                        return null;
                      },
                    ),

                    if (_codeSent) ...[
                      const SizedBox(height: 14),
                      Text(
                        AppStrings.tr('رمز التحقق (6 أرقام)'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('forgot_code_field'),
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textDirection: TextDirection.ltr,
                        style: AppTextStyles.bodyMd.copyWith(color: textColor),
                        decoration: InputDecoration(
                          fillColor: inputFillColor,
                          hintText: '123456',
                          counterText: '',
                        ),
                        validator: (v) {
                          if (!_codeSent) return null;
                          if ((v?.trim().length ?? 0) != 6) {
                            return AppStrings.tr('يرجى إدخال رمز التحقق المكون من 6 أرقام');
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('كلمة المرور الجديدة'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('forgot_new_password_field'),
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        style: AppTextStyles.bodyMd.copyWith(color: textColor),
                        decoration: InputDecoration(
                          fillColor: inputFillColor,
                          hintText: AppStrings.tr('8 أحرف على الأقل'),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (!_codeSent) return null;
                          if ((v?.length ?? 0) < 8) {
                            return AppStrings.tr('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('تأكيد كلمة المرور الجديدة'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('forgot_confirm_password_field'),
                        controller: _confirmPasswordController,
                        obscureText: _obscurePassword,
                        style: AppTextStyles.bodyMd.copyWith(color: textColor),
                        decoration: InputDecoration(
                          fillColor: inputFillColor,
                          hintText: AppStrings.tr('أعد إدخال كلمة المرور'),
                        ),
                        validator: (v) {
                          if (!_codeSent) return null;
                          if (v != _passwordController.text) {
                            return AppStrings.tr('كلمتا المرور غير متطابقتين');
                          }
                          return null;
                        },
                      ),
                    ],

                    SizedBox(height: 20),

                    // Primary Button
                    ElevatedButton(
                      key: const Key('forgot_submit_button'),
                      onPressed: _isSubmitting
                          ? null
                          : (_codeSent
                                ? _handleResetPassword
                                : _handleSendResetLink),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isSubmitting) ...[
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            _codeSent
                                ? AppStrings.tr('تأكيد وتحديث كلمة المرور')
                                : AppStrings.tr('إرسال رمز إعادة التعيين'),
                            style: AppTextStyles.labelLg.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _codeSent
                                ? Icons.check_circle_outline
                                : Icons.send_outlined,
                            size: 20,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                    if (_codeSent) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _isSubmitting ? null : _handleSendResetLink,
                        child: Text(AppStrings.tr('إعادة إرسال الرمز')),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Divider: أو
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            AppStrings.tr('أو'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Outlined Button: العودة إلى تسجيل الدخول
                    OutlinedButton(
                      key: const Key('forgot_back_to_login_button'),
                      onPressed: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          Navigator.of(
                            context,
                          ).pushReplacementNamed(AppRoutes.login);
                        }
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            AppStrings.tr('العودة إلى تسجيل الدخول'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: isDark
                                  ? AppColors.inversePrimary
                                  : AppColors.primaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward,
                            size: 18,
                            color: isDark
                                ? AppColors.inversePrimary
                                : AppColors.primaryContainer,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    Text(
                      AppStrings.tr('تطبيق AgriTech للزراعة الذكية'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySm.copyWith(
                        fontSize: 13,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
