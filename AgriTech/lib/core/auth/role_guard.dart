import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../../shared/widgets/agritech_header_banner.dart';
import '../config/app_state.dart';
import '../localization/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'demo_auth_service.dart';

/// Role-Based Access Control (RBAC) route guard widget.
/// Ensures Admin users only access Admin screens and Farmer users only access
/// Farmer screens, preventing unauthorized route access.
class RoleGuard extends StatelessWidget {
  const RoleGuard({super.key, required this.requiredRole, required this.child});

  final UserRole requiredRole;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.maybeOf(context);
    final currentRole = appState?.activeRole ?? UserRole.farmer;

    if (currentRole == requiredRole) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final strings = AppStrings.of(context);
    final targetRoute = AppRoutes.homeRouteForRole(currentRole);
    final targetButtonLabel = switch (currentRole) {
      UserRole.admin => strings.isAr
          ? AppStrings.tr('العودة إلى لوحة التحكم')
          : 'Back to Admin Dashboard',
      UserRole.buyer => strings.isAr
          ? AppStrings.tr('العودة إلى حساب المشتري')
          : 'Back to Buyer Account',
      UserRole.farmer => strings.isAr
          ? AppStrings.tr('العودة إلى الرئيسية للمزارع')
          : 'Back to Farmer Home',
    };

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('rbac_unauthorized_screen'),
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: strings.isAr ? 'وصول غير مصرح' : 'Unauthorized Access',
              subtitle: strings.isAr
                  ? 'التحكم بالصلاحيات والأدوار في النظام'
                  : 'Role-based access control',
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.onSurface
                      : AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: AppColors.errorSoftBackground,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.gpp_bad_outlined,
                        color: AppColors.error,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.tr('غير مصرح بالوصول إلى هذه الواجهة'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineSm.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      requiredRole == UserRole.admin
                          ? AppStrings.tr('هذه الواجهة مخصصة لحساب مسؤول النظام (Admin) فقط ولا يمكن لحساب المزارع الوصول إليها.')
                          : AppStrings.tr('هذه الواجهة مخصصة لحساب المزارع فقط، يرجى استخدام لوحة تحكم مسؤول النظام.'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMd.copyWith(color: subColor),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      key: const Key('rbac_redirect_button'),
                      onPressed: () {
                        Navigator.of(context).pushReplacementNamed(targetRoute);
                      },
                      icon: const Icon(Icons.home_outlined, size: 18),
                      label: Text(targetButtonLabel),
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
