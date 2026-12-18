import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 8: System Settings (`إعدادات النظام`).
class AdminSystemSettingsPage extends StatelessWidget {
  const AdminSystemSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final sys = appState.adminSystemSettings;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.home,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.of(context).tr('إعدادات النظام'),
              subtitle: AppStrings.of(context).tr('ضبط إعدادات المنصة، نموذج التشخيص الذكي، والمزامنة'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. AI Model Settings
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.psychology_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('إعدادات نموذج التشخيص الذكي (AI)'),
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('إصدار النموذج النشط:'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  sys.aiModelVersion,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('الحد الأدنى لنسبة الثقة المعتمدة:'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${sys.minConfidenceThreshold}%',
                              style: AppTextStyles.labelMd.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: sys.minConfidenceThreshold.toDouble(),
                          min: 50,
                          max: 95,
                          divisions: 9,
                          activeColor: AppColors.primaryContainer,
                          onChanged: (val) {
                            appState.updateAdminSystemSettings(
                              minConfidenceThreshold: val.round(),
                            );
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(AppStrings.of(context).tr('تحويل التشخيصات منخفضة الثقة للمراجعة البشرية'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: sys.autoFlagLowConfidence,
                          activeTrackColor: AppColors.primaryContainer,
                          onChanged: (val) {
                            appState.updateAdminSystemSettings(
                              autoFlagLowConfidence: val,
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. IoT & Sensor Synchronization Settings
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.sensors,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('إعدادات مزامنة الأجهزة والحساسات'),
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('فترة تحديث قراءات ESP32:'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: sys.sensorSyncIntervalMinutes,
                              items: const [5, 15, 30, 60]
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(AppStrings.of(context).tr('كل $m دقيقة')),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  appState.updateAdminSystemSettings(
                                    sensorSyncIntervalMinutes: val,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('تنبيه انقطاع الاتصال بعد:'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: sys.offlineAlertThresholdMinutes,
                              items: const [15, 30, 60, 120]
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(AppStrings.of(context).tr('$m دقيقة')),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  appState.updateAdminSystemSettings(
                                    offlineAlertThresholdMinutes: val,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Marketplace & Product Moderation Policies
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('سياسات مراجعة ونشر المنتجات'),
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(AppStrings.of(context).tr('اشتراط موافقة الإدارة قبل نشر منتجات المزارعين'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: sys.requireProductApprovalBeforePublish,
                          activeTrackColor: AppColors.primaryContainer,
                          onChanged: (val) {
                            appState.updateAdminSystemSettings(
                              requireProductApprovalBeforePublish: val,
                            );
                          },
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(AppStrings.of(context).tr('إشعار المزارع تلقائياً عند اعتماد أو رفض المنتج'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: sys.notifyFarmerOnProductReview,
                          activeTrackColor: AppColors.primaryContainer,
                          onChanged: (val) {
                            appState.updateAdminSystemSettings(
                              notifyFarmerOnProductReview: val,
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  ElevatedButton.icon(
                    key: const Key('admin_save_system_settings_btn'),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppStrings.of(context).tr('تم حفظ إعدادات النظام وتعميم السياسات بنجاح'),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(AppStrings.of(context).tr('حفظ إعدادات النظام')),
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
