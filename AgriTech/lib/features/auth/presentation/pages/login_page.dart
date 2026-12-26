import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../shared/widgets/social_auth_buttons.dart';

/// Screen 1: Login (`تسجيل الدخول`) — Faithful implementation of `agritech_8`.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isEmailSubmitting = false;
  String? _activeSocialProvider; // 'google' | 'facebook'
  bool _checkedExpiredSession = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedExpiredSession) {
      _checkedExpiredSession = true;
      final appState = AppStateScope.maybeOf(context);
      if (appState != null && appState.sessionExpired) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          appState.consumeSessionExpiredFlag();
          _showErrorSnackBar(AppStrings.of(context).sessionExpiredBanner);
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _isBusy => _isEmailSubmitting || _activeSocialProvider != null;

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('login_auth_error_snackbar'),
          content: Text(
            message,
            style: AppTextStyles.bodyMd.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showInfoSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppTextStyles.bodyMd.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.inverseSurface,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _handleLogin() async {
    if (_isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appState = AppStateScope.maybeOf(context);
    if (appState == null) return;

    final strings = AppStrings.of(context);
    setState(() => _isEmailSubmitting = true);
    try {
      final user = await appState.loginWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final targetRoute = await appState.resolvePostAuthRoute(user);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(e.localizedMessage(strings.isAr));
    } catch (_) {
      if (!mounted) return;
      _showErrorSnackBar(strings.loginGenericError);
    } finally {
      if (mounted) {
        setState(() => _isEmailSubmitting = false);
      }
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    if (_isBusy) return;
    final appState = AppStateScope.maybeOf(context);
    if (appState == null) return;

    final strings = AppStrings.of(context);
    setState(() => _activeSocialProvider = provider);
    try {
      final user = provider == 'google'
          ? await appState.signInWithGoogle()
          : await appState.signInWithFacebook();
      final targetRoute = await appState.resolvePostAuthRoute(user);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isCancelled) {
        _showInfoSnackBar(e.localizedMessage(strings.isAr));
      } else {
        _showErrorSnackBar(e.localizedMessage(strings.isAr));
      }
    } catch (_) {
      if (!mounted) return;
      _showErrorSnackBar(strings.socialLoginGenericError);
    } finally {
      if (mounted) {
        setState(() => _activeSocialProvider = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRestoring =
        AppStateScope.maybeOf(context)?.isRestoringSession ?? false;
    final isDisabled = _isBusy || isRestoring;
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
            // Top Agricultural Terrace Banner + Logo + Title (Fixed Header)
            AgriTechAuthHeader(
              title: strings.loginTitle,
              subtitle: strings.loginSubtitle,
            ),

            // Main White Form Sheet (rounded-t-[28px] — Scrollable Content Area)
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Email Label
                    Row(
                      children: [
                        Icon(
                          Icons.mail_outline,
                          size: 16,
                          color: isDark
                              ? AppColors.inversePrimary
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          strings.emailLabel,
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('login_email_field'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      textAlign: strings.isAr
                          ? TextAlign.right
                          : TextAlign.left,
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
                        if (text.isEmpty) {
                          return strings.emailRequiredError;
                        }
                        if (!text.contains('@')) {
                          return strings.emailInvalidError;
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Password Label
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: isDark
                              ? AppColors.inversePrimary
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          strings.passwordLabel,
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('login_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: strings.passwordHint,
                        suffixIcon: IconButton(
                          key: const Key('login_password_visibility_toggle'),
                          tooltip: strings.passwordShowTooltip,
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.outline,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return strings.passwordRequiredError;
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 6),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: InkWell(
                        key: const Key('forgot_password_link'),
                        onTap: () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.forgotPassword),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                strings.forgotPasswordLink,
                                style: AppTextStyles.bodySm.copyWith(
                                  color: isDark
                                      ? AppColors.inversePrimary
                                      : AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward,
                                size: 13,
                                color: isDark
                                    ? AppColors.inversePrimary
                                    : AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Primary Login CTA Button (#31691D)
                    ElevatedButton(
                      key: const Key('login_submit_button'),
                      onPressed: isDisabled ? null : _handleLogin,
                      child: (_isEmailSubmitting || isRestoring)
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  strings.loginTitle,
                                  style: AppTextStyles.labelLg.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.login,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                    ),

                    const SizedBox(height: 20),

                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            strings.orSignInWith,
                            style: AppTextStyles.labelSm.copyWith(
                              color: AppColors.outline,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Social Auth Buttons (Buyer-only via Firebase -> Laravel /auth/social)
                    SocialAuthButtons(
                      isDisabled: isDisabled,
                      loadingProvider: _activeSocialProvider,
                      onGoogleTap: () => _handleSocialLogin('google'),
                      onFacebookTap: () => _handleSocialLogin('facebook'),
                    ),

                    const SizedBox(height: 24),

                    // Register Navigation Link
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          strings.noAccountPrompt,
                          style: AppTextStyles.bodyMd.copyWith(color: subColor),
                        ),
                        InkWell(
                          key: const Key('go_to_register_link'),
                          onTap: () => Navigator.of(
                            context,
                          ).pushNamed(AppRoutes.register),
                          child: Text(
                            strings.createNewAccountLink,
                            style: AppTextStyles.labelLg.copyWith(
                              color: isDark
                                  ? AppColors.inversePrimary
                                  : AppColors.primaryContainer,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                              decorationColor: isDark
                                  ? AppColors.inversePrimary
                                  : AppColors.primaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                    Text(
                      strings.appFooterText,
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
