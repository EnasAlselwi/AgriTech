import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 13: Admin Account (`حسابي / إدارة الحساب الشخصي`).
/// Matches the visual design and structure of Farmer `MyAccountPage` (`agritech_13`),
/// tailored for the Administrator profile with `AdminBottomNavigation`.
class AdminAccountPage extends StatelessWidget {
  const AdminAccountPage({super.key});

  Future<void> _showEditAdminProfileSheet(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final nameCtrl = TextEditingController(text: appState.userFullName);
    final phoneCtrl = TextEditingController(text: appState.userPhone);
    bool isSaving = false;
    String? errorMessage;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return Directionality(
              textDirection: Directionality.of(context),
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: 20,
                  end: 20,
                  top: 18,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppStrings.of(context).tr('تعديل بيانات مسؤول النظام'),
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => Navigator.of(sheetContext).pop(),
                            icon: Icon(Icons.close, color: subColor),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Text(AppStrings.of(context).tr('الاسم الكامل'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('رقم الهاتف الرسمي'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            errorMessage!,
                            style: AppTextStyles.bodySm.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      setSheetState(() {
                                        isSaving = true;
                                        errorMessage = null;
                                      });
                                      try {
                                        await appState.updateProfile(
                                          fullName: nameCtrl.text.trim().isEmpty
                                              ? appState.userFullName
                                              : nameCtrl.text.trim(),
                                          email: appState.userEmail,
                                          phone: phoneCtrl.text.trim(),
                                          governorate: appState.userGovernorate,
                                          district: appState.userDistrict,
                                        );
                                        if (sheetContext.mounted) {
                                          Navigator.of(sheetContext).pop();
                                        }
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(AppStrings.of(context).tr('تم حفظ بيانات حساب مسؤول النظام بنجاح'),
                                              ),
                                            ),
                                          );
                                        }
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage = e.userMessageAr;
                                        });
                                      } catch (_) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage =
                                              'تعذر حفظ التعديلات. يرجى المحاولة مرة أخرى.';
                                        });
                                      }
                                    },
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check, size: 18),
                              label: Text(
                                isSaving ? AppStrings.of(context).tr('جاري الحفظ...') : AppStrings.of(context).tr('حفظ التعديلات'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.of(sheetContext).pop(),
                              child: Text(AppStrings.of(context).tr('إلغاء')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: isDark
            ? AppColors.onSurface
            : AppColors.authBannerBackground,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.account,
        ),
        body: Column(
          children: [
            AgriTechInternalHeader(
              title: AppStrings.of(context).tr('حسابي'),
              subtitle: AppStrings.of(context).tr('إدارة الحساب الشخصي وصلاحيات مسؤول النظام'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Admin Profile Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer.withValues(
                                  alpha: 0.12,
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryContainer.withValues(
                                    alpha: 0.35,
                                  ),
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 42,
                                color: AppColors.primaryContainer,
                              ),
                            ),
                            Positioned(
                              bottom: 2,
                              right: 2,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: cardBg, width: 2),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          appState.userFullName,
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            appState.userEmail,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3 Admin KPI Stat Tiles
                        Row(
                          children: [
                            Expanded(
                              child: _AdminStatTile(
                                value: '${appState.adminFarmers.length}',
                                label: AppStrings.of(context).tr('المزارعون'),
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _AdminStatTile(
                                value: AppStrings.of(context).tr('${appState.adminDevices.length} جهاز'),
                                label: AppStrings.of(context).tr('الأجهزة'),
                                isDark: isDark,
                                textColor: AppColors.primaryContainer,
                                subColor: subColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _AdminStatTile(
                                value: '${appState.adminProducts.length}',
                                label: AppStrings.of(context).tr('المنتجات'),
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const Key('admin_edit_profile_btn'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryContainer,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () =>
                                _showEditAdminProfileSheet(context),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: Text(AppStrings.of(context).tr('تعديل الملف الشخصي'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Account Data Card (`بيانات الحساب`)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.badge_outlined,
                                    color: AppColors.primaryContainer,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      AppStrings.of(context).tr('بيانات الحساب'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.headlineSm.copyWith(
                                        color: textColor,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => Navigator.of(
                                context,
                              ).pushNamed(AppRoutes.adminSystemSettings),
                              icon: const Icon(
                                Icons.settings_suggest_outlined,
                                size: 16,
                                color: AppColors.primaryContainer,
                              ),
                              label: Text(AppStrings.of(context).tr('إعدادات النظام'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: AppColors.primaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.person_outline,
                          label: AppStrings.of(context).tr('الاسم الكامل'),
                          value: appState.userFullName,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.mail_outline,
                          label: AppStrings.of(context).tr('البريد الإلكتروني'),
                          value: appState.userEmail,
                          isLtr: true,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.phone_outlined,
                          label: AppStrings.of(context).tr('رقم الهاتف'),
                          value: appState.userPhone,
                          isLtr: true,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: AppColors.primaryContainer,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(AppStrings.of(context).tr('صفة الحساب (غير قابلة للتعديل الذاتي)'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryFixed,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '● ${appState.userRole} (Admin)',
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.location_on_outlined,
                          label: AppStrings.of(context).tr('المقر الإداري'),
                          value:
                              AppStrings.of(context).tr('محافظة ${appState.userGovernorate}، ${appState.userDistrict}'),
                          textColor: textColor,
                          subColor: subColor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Soft Red Logout Button (`تسجيل الخروج`)
                  ElevatedButton.icon(
                    key: const Key('admin_account_logout_btn'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.errorSoftBackground,
                      foregroundColor: const Color(0xFFB91C1C),
                      elevation: 0,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: const Color(
                            0xFFB91C1C,
                          ).withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    onPressed: () => showAgriTechLogoutDialog(context),
                    icon: const Icon(Icons.logout, size: 20),
                    label: Text(AppStrings.of(context).tr('تسجيل الخروج'),
                      style: AppTextStyles.labelLg.copyWith(
                        color: const Color(0xFFB91C1C),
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

class _AdminStatTile extends StatelessWidget {
  const _AdminStatTile({
    required this.value,
    required this.label,
    required this.isDark,
    required this.textColor,
    required this.subColor,
  });

  final String value;
  final String label;
  final bool isDark;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.onSurface : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.labelLg.copyWith(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.labelSm.copyWith(
              color: subColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminAccountDataRow extends StatelessWidget {
  const _AdminAccountDataRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.isLtr = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primaryContainer, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelSm.copyWith(color: subColor),
              ),
              const SizedBox(height: 2),
              isLtr
                  ? Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value,
                        style: AppTextStyles.labelLg.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : Text(
                      value,
                      style: AppTextStyles.labelLg.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
  }
}
