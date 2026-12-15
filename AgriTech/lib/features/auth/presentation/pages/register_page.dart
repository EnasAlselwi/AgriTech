import 'package:flutter/material.dart';

import '../../../../core/auth/auth_user.dart';
import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../shared/widgets/social_auth_buttons.dart';
import '../../../../core/localization/app_strings.dart';

/// Screen 2: Create Account (`إنشاء حساب جديد`) — Faithful implementation of `agritech_2`.
/// Supports Farmer (`farmer`) and Buyer (`buyer`) email/password registration
/// aligned with Laravel `POST /api/v1/auth/register` (never `admin`), plus
/// buyer-only Google and Facebook social authentication via Firebase.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  UserRole _selectedRole = UserRole.farmer; // UserRole.farmer | UserRole.buyer
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  String? _activeSocialProvider; // 'google' | 'facebook'

  bool get _isBusy => _isSubmitting || _activeSocialProvider != null;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('register_auth_error_snackbar'),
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

  (String firstName, String lastName) _splitFullName(String rawName) {
    final parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return ('', '');
    if (parts.length == 1) return (parts.first, parts.first);
    return (parts.first, parts.sublist(1).join(' '));
  }

  Future<void> _handleRegistration() async {
    if (_isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appState = AppStateScope.maybeOf(context);
    if (appState == null) return;

    final (firstName, lastName) = _splitFullName(_nameController.text);
    final phone = _phoneController.text.trim();

    setState(() => _isSubmitting = true);
    try {
      final user = await appState.registerWithEmail(
        username: _usernameController.text.trim(),
        firstName: firstName,
        lastName: lastName,
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: phone.isEmpty ? null : phone,
        role: _selectedRole,
      );
      if (!mounted) return;
      _showInfoSnackBar(AppStrings.of(context).tr('تم إنشاء حسابك بنجاح! مرحباً بك في AgriTech'));
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.homeRouteForRole(user.role),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(e.userMessageAr);
    } catch (_) {
      if (!mounted) return;
      _showErrorSnackBar(AppStrings.of(context).tr('تعذر إنشاء الحساب حالياً. يرجى المحاولة مرة أخرى.'));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleSocialLogin(String provider) async {
    if (_isBusy) return;
    final appState = AppStateScope.maybeOf(context);
    if (appState == null) return;

    setState(() => _activeSocialProvider = provider);
    try {
      final user = provider == 'google'
          ? await appState.signInWithGoogle()
          : await appState.signInWithFacebook();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.homeRouteForRole(user.role),
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isCancelled) {
        _showInfoSnackBar(e.userMessageAr);
      } else {
        _showErrorSnackBar(e.userMessageAr);
      }
    } catch (_) {
      if (!mounted) return;
      _showErrorSnackBar(
        AppStrings.of(context).tr('تعذر إكمال التسجيل الاجتماعي. يرجى المحاولة مرة أخرى.'),
      );
    } finally {
      if (mounted) {
        setState(() => _activeSocialProvider = null);
      }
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

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechAuthHeader(
              title: AppStrings.of(context).tr('إنشاء حساب جديد'),
              subtitle: AppStrings.of(context).tr('أنشئ حسابك للبدء في استخدام تطبيق AgriTech'),
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Account Type Selector (Farmer / Buyer — never Admin)
                    Text(AppStrings.of(context).tr('نوع الحساب'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            key: const Key('register_role_farmer'),
                            label: Center(child: Text(AppStrings.of(context).tr('مزارع'))),
                            selected: _selectedRole == UserRole.farmer,
                            showCheckmark: false,
                            selectedColor: AppColors.primaryContainer
                                .withValues(alpha: 0.16),
                            labelStyle: AppTextStyles.labelMd.copyWith(
                              color: _selectedRole == UserRole.farmer
                                  ? AppColors.primaryContainer
                                  : textColor,
                              fontWeight: _selectedRole == UserRole.farmer
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            onSelected: _isBusy
                                ? null
                                : (_) => setState(
                                    () => _selectedRole = UserRole.farmer,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            key: const Key('register_role_buyer'),
                            label: Center(child: Text(AppStrings.of(context).tr('مشتري'))),
                            selected: _selectedRole == UserRole.buyer,
                            showCheckmark: false,
                            selectedColor: AppColors.primaryContainer
                                .withValues(alpha: 0.16),
                            labelStyle: AppTextStyles.labelMd.copyWith(
                              color: _selectedRole == UserRole.buyer
                                  ? AppColors.primaryContainer
                                  : textColor,
                              fontWeight: _selectedRole == UserRole.buyer
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            onSelected: _isBusy
                                ? null
                                : (_) => setState(
                                    () => _selectedRole = UserRole.buyer,
                                  ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Field 1: Full Name (mapped to first_name & last_name)
                    Text(AppStrings.of(context).tr('الاسم الكامل'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_name_field'),
                      controller: _nameController,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: AppStrings.of(context).tr('أدخل اسمك الكامل (الاسم الأول والأخير)'),
                        suffixIcon: const Icon(
                          Icons.badge_outlined,
                          size: 20,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return AppStrings.of(context).tr('يرجى إدخال الاسم الكامل');
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Field 1b: Username (required by OpenAPI RegisterRequest)
                    Text(AppStrings.of(context).tr('اسم المستخدم'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_username_field'),
                      controller: _usernameController,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.start,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: 'ahmed_farmer',
                        hintTextDirection: TextDirection.ltr,
                        suffixIcon: const Icon(
                          Icons.person_outline,
                          size: 20,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) {
                          return AppStrings.of(context).tr('يرجى إدخال اسم المستخدم');
                        }
                        if (text.contains(' ')) {
                          return AppStrings.of(context).tr('اسم المستخدم يجب ألا يحتوي على مسافات');
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Field 2: Email
                    Text(AppStrings.of(context).tr('البريد الإلكتروني'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_email_field'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.start,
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
                          return AppStrings.of(context).tr('يرجى إدخال بريد إلكتروني صحيح');
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Field 2b: Optional Phone (nullable at registration per OpenAPI v2.0.0)
                    Text(AppStrings.of(context).tr('رقم الهاتف (اختياري)'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_phone_field'),
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.start,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: '+967 77X XXX XXX',
                        hintTextDirection: TextDirection.ltr,
                        suffixIcon: const Icon(
                          Icons.phone_outlined,
                          size: 20,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Field 3: Password
                    Text(AppStrings.of(context).tr('كلمة المرور'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: AppStrings.of(context).tr('أدخل كلمة المرور'),
                        suffixIcon: IconButton(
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
                        if (value == null || value.length < 8) {
                          return AppStrings.of(context).tr('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: Text(AppStrings.of(context).tr('8 أحرف على الأقل، مع حرف كبير وحرف صغير ورقم.'),
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Field 4: Confirm Password
                    Text(AppStrings.of(context).tr('تأكيد كلمة المرور'),
                      style: AppTextStyles.labelMd.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      key: const Key('register_confirm_password_field'),
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      style: AppTextStyles.bodyMd.copyWith(color: textColor),
                      decoration: InputDecoration(
                        fillColor: inputFillColor,
                        hintText: AppStrings.of(context).tr('أعد إدخال كلمة المرور'),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.outline,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return AppStrings.of(context).tr('كلمتا المرور غير متطابقتين');
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // Primary CTA Button: إنشاء حساب + person_add
                    ElevatedButton(
                      key: const Key('register_submit_button'),
                      onPressed: _isBusy ? null : _handleRegistration,
                      child: _isSubmitting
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
                                Flexible(
                                  child: Text(
                                    AppStrings.of(context).tr('إنشاء حساب'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.person_add_alt_1_outlined,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                    ),

                    const SizedBox(height: 20),

                    // Divider: أو أنشئ حسابك باستخدام
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Flexible(
                          flex: 0,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              AppStrings.of(context).tr('أو أنشئ حسابك باستخدام'),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.outline,
                              ),
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),

                    const SizedBox(height: 18),

                    SocialAuthButtons(
                      isDisabled: _isBusy,
                      loadingProvider: _activeSocialProvider,
                      onGoogleTap: () => _handleSocialLogin('google'),
                      onFacebookTap: () => _handleSocialLogin('facebook'),
                    ),

                    const SizedBox(height: 24),

                    // Footer Link: لديك حساب بالفعل؟ تسجيل الدخول
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          AppStrings.of(context).tr('لديك حساب بالفعل؟'),
                          style: AppTextStyles.bodyMd.copyWith(color: subColor),
                        ),
                        InkWell(
                          key: const Key('back_to_login_link'),
                          onTap: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              Navigator.of(
                                context,
                              ).pushReplacementNamed(AppRoutes.login);
                            }
                          },
                          child: Text(
                            AppStrings.of(context).tr('تسجيل الدخول'),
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
                    Text(AppStrings.of(context).tr('تطبيق AgriTech للزراعة الذكية'),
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
