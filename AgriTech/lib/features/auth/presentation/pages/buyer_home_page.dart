import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Authenticated landing screen for Buyer accounts (`role == 'buyer'`) signed in
/// via Email/Password, Google, or Facebook authentication.
///
/// Reuses the exact AgriTech visual identity (`AgriTechInternalHeader` and
/// `AgriTechWhiteSheetContainer`) without altering Farmer or Admin flows.
class BuyerHomePage extends StatelessWidget {
  const BuyerHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final user = appState.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final strings = AppStrings.of(context);
    final hasPhone = user?.hasPhone ?? false;
    final buyerName = user?.fullName ?? appState.userFullName;
    final buyerEmail = user?.email ?? appState.userEmail;
    final profileStatusLabel = (user?.buyerProfile?.isComplete ?? false)
        ? strings.tr('مكتمل')
        : strings.tr('غير مكتمل');

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('buyer_home_screen'),
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AgriTechInternalHeader(
              title: 'حساب المشتري',
              subtitle: 'مرحباً بك في منصة AgriTech للمنتجات الزراعية',
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer.withValues(
                              alpha: 0.12,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shopping_bag_outlined,
                            size: 36,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          buyerName,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            buyerEmail,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryFixed,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                strings.tr('صفة الحساب: مشتري'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                strings.isAr
                                    ? 'حالة الملف: $profileStatusLabel'
                                    : 'Profile Status: $profileStatusLabel',
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!hasPhone)
                    Container(
                      key: const Key('buyer_missing_phone_notice'),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Color(0xFFB45309),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              strings.isAr
                                  ? 'لم يتم ربط رقم هاتف بحسابك بعد. سيُطلب إدخال رقم الهاتف عند إتمام أول طلب حجز.'
                                  : 'No phone number is linked to your account yet. A phone number will be required before confirming your first reservation order.',
                              style: AppTextStyles.bodySm.copyWith(
                                color: const Color(0xFF92400E),
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!hasPhone) const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.tr('بيانات الحساب الموثقة'),
                          style: AppTextStyles.labelLg.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Divider(height: 18),
                        _BuyerDetailLine(
                          label: strings.tr('اسم المستخدم'),
                          value: user?.username ?? '-',
                          textColor: textColor,
                          subColor: subColor,
                          isLtr: true,
                        ),
                        const SizedBox(height: 10),
                        _BuyerDetailLine(
                          label: strings.tr('رقم الهاتف'),
                          value: hasPhone
                              ? user!.phone!
                              : strings.tr('غير مضاف بعد'),
                          textColor: textColor,
                          subColor: subColor,
                          isLtr: hasPhone,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    key: const Key('buyer_logout_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.errorSoftBackground,
                      foregroundColor: AppColors.error,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => showAgriTechLogoutDialog(context),
                    icon: const Icon(Icons.logout, size: 20),
                    label: Text(
                      strings.logoutTitle,
                      style: AppTextStyles.labelLg.copyWith(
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

class _BuyerDetailLine extends StatelessWidget {
  const _BuyerDetailLine({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.isLtr = false,
  });

  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodySm.copyWith(color: subColor)),
        isLtr
            ? Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  value,
                  style: AppTextStyles.labelMd.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            : Text(
                value,
                style: AppTextStyles.labelMd.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ],
    );
  }
}
