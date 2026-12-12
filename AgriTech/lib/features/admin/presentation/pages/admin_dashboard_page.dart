import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Admin Screen 1: Admin Dashboard (`لوحة التحكم / ملخص إدارة النظام`).
/// Main landing screen for authenticated Administrator accounts (`admin@agritech.test`).
class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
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

    final pendingProductsCount = appState.adminProducts
        .where((p) => p.reviewStatus == 'pending')
        .length;
    final maintenanceDevicesCount = appState.adminDevices
        .where((d) => d.status == 'maintenance')
        .length;
    final farmersCount = appState.adminFarmers.isNotEmpty
        ? appState.adminFarmers.length
        : ((appState.adminSummary['farmers_count'] as num?)?.toInt() ?? 0);
    final summaryProductsCount =
        ((appState.adminSummary['products_pending'] as num?)?.toInt() ?? 0) +
        ((appState.adminSummary['products_approved'] as num?)?.toInt() ?? 0);
    final productsCount = appState.adminProducts.isNotEmpty
        ? appState.adminProducts.length
        : summaryProductsCount;
    final devicesCount = appState.adminDevices.isNotEmpty
        ? appState.adminDevices.length
        : ((appState.adminSummary['esp32_devices_active'] as num?)?.toInt() ??
              0);
    final diagnosesCount = appState.adminDiagnosisLogs.isNotEmpty
        ? appState.adminDiagnosisLogs.length
        : ((appState.adminReportsOverview['diagnoses_count'] as num?)
                  ?.toInt() ??
              0);

    final isInitialLoading =
        appState.isSyncingData && appState.adminSummary.isEmpty;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.home,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AgriTechInternalHeader(
              title: 'لوحة التحكم',
              subtitle: 'ملخص إدارة النظام والعمليات الزراعية',
              replaceSettingsWithBackWhenCanPop: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (appState.isSyncingData) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: const LinearProgressIndicator(minHeight: 3),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // 1. System Summary Card (`ملخص إدارة النظام`)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ambientShadow,
                          blurRadius: 12,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'ملخص إدارة النظام',
                                  style: AppTextStyles.headlineSm.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                appState.isSyncingData
                                    ? 'جاري التحديث...'
                                    : 'محدث الآن',
                                style: AppTextStyles.labelSm.copyWith(
                                  fontSize: 10.5,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.adminFarmers),
                                  child: _DashKpiCol(
                                    icon: Icons.people_outline,
                                    color: AppColors.primary,
                                    value: isInitialLoading
                                        ? '...'
                                        : '$farmersCount',
                                    label: 'المزارعون',
                                    subColor: subColor,
                                  ),
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.adminProducts),
                                  child: _DashKpiCol(
                                    icon: Icons.view_in_ar_outlined,
                                    color: const Color(0xFFF97316),
                                    value: isInitialLoading
                                        ? '...'
                                        : '$productsCount',
                                    label: 'المنتجات',
                                    subColor: subColor,
                                  ),
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.adminDevices),
                                  child: _DashKpiCol(
                                    icon: Icons.memory_outlined,
                                    color: AppColors.primary,
                                    value: isInitialLoading
                                        ? '...'
                                        : '$devicesCount',
                                    label: 'الأجهزة',
                                    subColor: subColor,
                                  ),
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed(AppRoutes.adminDiagnosisHistory),
                                  child: _DashKpiCol(
                                    icon: Icons.eco_outlined,
                                    color: AppColors.primary,
                                    value: isInitialLoading
                                        ? '...'
                                        : '$diagnosesCount',
                                    label: 'التشخيصات',
                                    subColor: subColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Urgent Moderation & Maintenance Banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF286018),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.ambientShadow,
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'مهام المراجعة والمتابعة الفورية',
                                      style: AppTextStyles.labelLg.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'طلبات المنتجات وحالة الحساسات الميدانية',
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: Colors.white.withValues(
                                          alpha: 0.85,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                key: const Key('admin_dash_pending_products'),
                                onTap: () => Navigator.of(
                                  context,
                                ).pushNamed(AppRoutes.adminProducts),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$pendingProductsCount منتج',
                                        style: AppTextStyles.headlineSm
                                            .copyWith(
                                              color: const Color(0xFFFDE68A),
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'بانتظار مراجعة النشر',
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                key: const Key(
                                  'admin_dash_maintenance_devices',
                                ),
                                onTap: () => Navigator.of(
                                  context,
                                ).pushNamed(AppRoutes.adminDevices),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$maintenanceDevicesCount أجهزة',
                                        style: AppTextStyles.headlineSm
                                            .copyWith(
                                              color: const Color(0xFFFCA5A5),
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'بحاجة لصيانة وفحص',
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 3. System Management Modules (`أقسام إدارة النظام`)
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 18,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'أقسام إدارة النظام المتكاملة',
                        style: AppTextStyles.headlineSm.copyWith(
                          fontSize: 16,
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _AdminModuleCard(
                    key: const Key('admin_module_farmers'),
                    icon: Icons.people_alt_outlined,
                    title: 'إدارة المزارعين',
                    subtitle:
                        'متابعة حسابات المزارعين المسجلين ومزارعهم وحالة التفعيل (${appState.adminFarmers.length})',
                    badgeText: '$farmersCount مزارع',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.adminFarmers),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_products'),
                    icon: Icons.view_in_ar_outlined,
                    title: 'إدارة المنصة والمنتجات',
                    subtitle:
                        'مراجعة المنتجات المنشورة من المزارعين واعتمادها أو إيقافها',
                    badgeText: '$productsCount منتج',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.adminProducts),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_diseases'),
                    icon: Icons.coronavirus_outlined,
                    title: 'إدارة أمراض النباتات',
                    subtitle:
                        'إدارة قاعدة بيانات أمراض البن والأعراض ومستويات الخطورة',
                    badgeText: '${appState.adminDiseases.length} أمراض',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.adminDiseases),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_treatments'),
                    icon: Icons.healing_outlined,
                    title: 'إدارة المعالجات والعلاجات',
                    subtitle:
                        'تحديث البروتوكولات العلاجية والوقائية المعتمدة للأمراض',
                    badgeText: '${appState.adminTreatments.length} معالجات',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.adminTreatments),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_rules'),
                    icon: Icons.tune_outlined,
                    title: 'إدارة القواعد والتوصيات الزراعية',
                    subtitle:
                        'ضبط عتبات الحساسات وقواعد التوصيات الذكية التلقائية',
                    badgeText: '${appState.adminRules.length} قواعد',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.adminRules),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_content'),
                    icon: Icons.menu_book_outlined,
                    title: 'إدارة المحتوى والمراجع الزراعية',
                    subtitle:
                        'إدارة الأدلة الإرشادية والمراجع العلمية والنشرات الموسمية',
                    badgeText:
                        '${appState.adminContentReferences.length} مراجع',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.adminContent),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_diagnosis_history'),
                    icon: Icons.history_edu_outlined,
                    title: 'سجل التشخيصات العام',
                    subtitle:
                        'مراجعة جميع عمليات تشخيص الأمراض عبر مزارع المنصة',
                    badgeText: '$diagnosesCount تشخيص',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.adminDiagnosisHistory),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_devices'),
                    icon: Icons.memory_outlined,
                    title: 'إدارة الأجهزة والحساسات',
                    subtitle:
                        'متابعة المحطات ووحدات ESP32 والحساسات المربوطة بالمزارع',
                    badgeText: '$devicesCount جهاز',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.adminDevices),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_reports'),
                    icon: Icons.bar_chart_rounded,
                    title: 'التقارير والإحصاءات',
                    subtitle:
                        'تحليل شامل لبيانات النظام وأداء المزارع والأجهزة',
                    badgeText: 'تقارير حية',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.adminReports),
                  ),
                  const SizedBox(height: 10),
                  _AdminModuleCard(
                    key: const Key('admin_module_system_settings'),
                    icon: Icons.settings_suggest_outlined,
                    title: 'إعدادات النظام',
                    subtitle:
                        'ضبط إعدادات نموذج التشخيص الذكي ومزامنة الأجهزة وسياسات النشر',
                    badgeText: 'النظام',
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: textColor,
                    subColor: subColor,
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.adminSystemSettings),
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

class _DashKpiCol extends StatelessWidget {
  const _DashKpiCol({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.subColor,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10.5,
            color: subColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _AdminModuleCard extends StatelessWidget {
  const _AdminModuleCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.cardBg,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color cardBg;
  final Color borderColor;
  final Color textColor;
  final Color subColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.badgeSoftGreen,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AppColors.primary, size: 23),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: AppTextStyles.labelLg.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.badgeSoftGreen,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          badgeText,
                          style: AppTextStyles.labelSm.copyWith(
                            fontSize: 10,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodySm.copyWith(
                      fontSize: 11.5,
                      color: subColor,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: subColor, size: 20),
          ],
        ),
      ),
    );
  }
}
