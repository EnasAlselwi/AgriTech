import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 11: Reports and Statistics (`التقارير والاحصاءات`).
/// Faithful implementation of `design_reference/stitch_agritech_admin/.../agritech_1/code.html`
/// and `screen.png`.
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  String _selectedPeriod = '30'; // '7' | '30' | '90'
  int _selectedViewTab = 0; // 0: لوحة الإحصاءات, 1: التقارير التفصيلية

  static const Map<String, String> _periodLabels = {
    '7': 'آخر 7 أيام',
    '30': 'آخر 30 يوم',
    '90': 'آخر 90 يوم',
  };

  Future<void> _showCreateCustomReportModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final titleCtrl = TextEditingController();
    String selectedScope = 'جميع المزارع والأجهزة';
    String? errorText;

    final scopes = const [
      'جميع المزارع والأجهزة',
      'تصنيف التشخيصات فقط',
      'قراءات البيئة فقط',
      'توزيع المنتجات حسب الفئة',
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: Directionality.of(context),
              child: Dialog(
                key: const Key('admin_create_report_modal'),
                backgroundColor: cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                insetPadding: const EdgeInsets.symmetric(horizontal: 20),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              AppStrings.of(context).tr('إنشاء تقرير مخصص'),
                              style: AppTextStyles.headlineSm.copyWith(
                                color: isDark
                                    ? AppColors.inversePrimary
                                    : AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      Text(AppStrings.of(context).tr('اسم التقرير'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_report_name_field'),
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('مثال: تقرير أداء المزارع الشهري'),
                          errorText: errorText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(AppStrings.of(context).tr('نطاق البيانات'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: selectedScope,
                        items: scopes
                            .map(
                              (s) => DropdownMenuItem<String>(
                                value: s,
                                child: Text(
                                  s,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedScope = val);
                          }
                        },
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              key: const Key('admin_confirm_create_report_btn'),
                              onPressed: () {
                                final title = titleCtrl.text.trim();
                                if (title.isEmpty) {
                                  setDialogState(() {
                                    errorText = AppStrings.of(context).tr('يرجى إدخال اسم التقرير');
                                  });
                                  return;
                                }
                                appState.createAdminCustomReport(
                                  title: title,
                                  scope: selectedScope,
                                  periodLabel:
                                      _periodLabels[_selectedPeriod] ??
                                      'آخر 30 يوم',
                                );
                                Navigator.of(dialogContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppStrings.of(context).tr('تم إنشاء التقرير المخصص بنجاح'),
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.of(context).tr('إنشاء الآن')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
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

    final overview = appState.adminReportsOverview;
    final summary = appState.adminSummary;
    final kpi = _ReportKpiData(
      label: AppStrings.of(context).tr(
        _periodLabels[_selectedPeriod] ?? 'آخر 30 يوم',
      ),
      farmers: appState.adminFarmers.isNotEmpty
          ? appState.adminFarmers.length
          : ((overview['farmers_count'] as num?)?.toInt() ??
                (summary['farmers_count'] as num?)?.toInt() ??
                0),
      farms: (overview['active_farms_count'] as num?)?.toInt() ??
          (summary['farms_count'] as num?)?.toInt() ??
          0,
      products: appState.adminProducts.isNotEmpty
          ? appState.adminProducts.length
          : (((overview['products_pending'] as num?)?.toInt() ?? 0) +
                ((overview['products_approved'] as num?)?.toInt() ?? 0)),
      diagnoses: appState.adminDiagnosisLogs.isNotEmpty
          ? appState.adminDiagnosisLogs.length
          : ((overview['diagnoses_count'] as num?)?.toInt() ?? 0),
    );

    final healthyCount = appState.adminDiagnosisLogs
        .where((d) => d.statusType == 'healthy')
        .length;
    final infectedCount = appState.adminDiagnosisLogs
        .where((d) => d.statusType == 'confirmed')
        .length;
    final pendingDiagCount = appState.adminDiagnosisLogs
        .where((d) => d.statusType != 'healthy' && d.statusType != 'confirmed')
        .length;
    final totalDiagCount = appState.adminDiagnosisLogs.isNotEmpty
        ? appState.adminDiagnosisLogs.length
        : kpi.diagnoses;

    final connectedDevCount = appState.adminDevices
        .where((d) => d.status == 'connected')
        .length;
    final offlineDevCount = appState.adminDevices
        .where((d) => d.status == 'offline')
        .length;
    final maintDevCount = appState.adminDevices
        .where((d) => d.status == 'maintenance')
        .length;
    final totalDevCount = appState.adminDevices.length;

    final categoryCounts = <String, int>{};
    for (final p in appState.adminProducts) {
      final cat = p.category.trim().isEmpty ? 'أخرى' : p.category.trim();
      categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;
    }
    final sortedCategories = categoryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCategories = sortedCategories.take(5).toList();
    const categoryPalette = [
      Color(0xFF3D7C22),
      Color(0xFF84CC16),
      Color(0xFFF59E0B),
      Color(0xFF854D0E),
      Color(0xFFD6C7A9),
    ];

    final diseaseCounts = <String, int>{};
    for (final d in appState.adminDiagnosisLogs) {
      if (d.statusType == 'healthy') continue;
      final name = d.diseaseName.trim();
      if (name.isEmpty || name == '-' || name == 'سليم') continue;
      diseaseCounts[name] = (diseaseCounts[name] ?? 0) + 1;
    }
    final totalDiseaseHits = diseaseCounts.values.fold<int>(0, (a, b) => a + b);
    final topDiseases = (diseaseCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(4)
        .toList();
    const diseasePalette = [
      Color(0xFF3D7C22),
      Color(0xFF74B743),
      Color(0xFF84CC16),
      Color(0xFFB7D99C),
    ];

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.reports,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.of(context).tr('التقارير والاحصاءات'),
              subtitle: AppStrings.of(context).tr('تحليل شامل لبيانات النظام وأداء المزارع والأجهزة.'),
              replaceSettingsWithBackWhenCanPop: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. General Summary Card (`ملخص عام`)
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
                            Expanded(
                              child: Row(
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
                                  Expanded(
                                    child: Text(
                                      AppStrings.of(context).tr('ملخص عام'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.headlineSm.copyWith(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              key: const Key('admin_reports_period_button'),
                              onSelected: (period) {
                                setState(() => _selectedPeriod = period);
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: '7',
                                  child: Text(AppStrings.of(context).tr('آخر 7 أيام')),
                                ),
                                PopupMenuItem(
                                  value: '30',
                                  child: Text(AppStrings.of(context).tr('آخر 30 يوم')),
                                ),
                                PopupMenuItem(
                                  value: '90',
                                  child: Text(AppStrings.of(context).tr('آخر 90 يوم')),
                                ),
                              ],
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      kpi.label,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.keyboard_arrow_down,
                                      size: 16,
                                      color: subColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _ReportKpiColumn(
                                  icon: Icons.people_outline,
                                  iconColor: AppColors.primary,
                                  value: '${kpi.farmers}',
                                  valueColor: AppColors.primary,
                                  label: AppStrings.of(context).tr('مزارع مسجل'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ReportKpiColumn(
                                  icon: Icons.home_work_outlined,
                                  iconColor: AppColors.primary,
                                  value: '${kpi.farms}',
                                  valueColor: AppColors.primary,
                                  label: AppStrings.of(context).tr('مزرعة نشطة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ReportKpiColumn(
                                  icon: Icons.view_in_ar_outlined,
                                  iconColor: const Color(0xFFF97316),
                                  value: '${kpi.products}',
                                  valueColor: const Color(0xFFF97316),
                                  label: AppStrings.of(context).tr('منتج منشور'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ReportKpiColumn(
                                  icon: Icons.eco_outlined,
                                  iconColor: AppColors.primary,
                                  value: '${kpi.diagnoses}',
                                  valueColor: AppColors.primary,
                                  label: AppStrings.of(context).tr('تشخيص'),
                                  subColor: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. View Tabs (`لوحة الإحصاءات` | `التقارير التفصيلية`)
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const Key('admin_reports_tab_stats'),
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => setState(() => _selectedViewTab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedViewTab == 0
                                  ? AppColors.primary
                                  : (isDark
                                        ? AppColors.onSurface
                                        : AppColors.surfaceContainer),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.bar_chart_rounded,
                                  size: 18,
                                  color: _selectedViewTab == 0
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppStrings.of(context).tr('لوحة الإحصاءات'),
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelMd.copyWith(
                                      color: _selectedViewTab == 0
                                          ? Colors.white
                                          : textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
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
                          key: const Key('admin_reports_tab_detailed'),
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => setState(() => _selectedViewTab = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedViewTab == 1
                                  ? AppColors.primary
                                  : (isDark
                                        ? AppColors.onSurface
                                        : AppColors.surfaceContainer),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 18,
                                  color: _selectedViewTab == 1
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppStrings.of(context).tr('التقارير التفصيلية'),
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelMd.copyWith(
                                      color: _selectedViewTab == 1
                                          ? Colors.white
                                          : textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 3. Donut Charts Row (`تصنيف التشخيصات` & `حالة الأجهزة`)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Right Card: تصنيف التشخيصات
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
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
                                    Icons.eco_outlined,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(AppStrings.of(context).tr('تصنيف التشخيصات'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _LegendRow(
                                          color: const Color(0xFF529438),
                                          label: AppStrings.of(context).tr('سليم ($healthyCount)'),
                                          textColor: textColor,
                                        ),
                                        const SizedBox(height: 6),
                                        _LegendRow(
                                          color: const Color(0xFFF59E0B),
                                          label: AppStrings.of(context).tr('مريض ($infectedCount)'),
                                          textColor: textColor,
                                        ),
                                        const SizedBox(height: 6),
                                        _LegendRow(
                                          color: const Color(0xFFEF4444),
                                          label: AppStrings.of(context).tr('غير محدد ($pendingDiagCount)'),
                                          textColor: textColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _DonutChartWidget(
                                    size: 72,
                                    centerValue: '$totalDiagCount',
                                    centerLabel: AppStrings.of(context).tr('تشخيص'),
                                    textColor: textColor,
                                    subColor: subColor,
                                    segments: [
                                      _DonutSegment(
                                        value: healthyCount.toDouble(),
                                        color: const Color(0xFF529438),
                                      ),
                                      _DonutSegment(
                                        value: infectedCount.toDouble(),
                                        color: const Color(0xFFF59E0B),
                                      ),
                                      _DonutSegment(
                                        value: pendingDiagCount.toDouble(),
                                        color: const Color(0xFFEF4444),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Left Card: حالة الأجهزة
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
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
                                    Icons.memory_outlined,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(AppStrings.of(context).tr('حالة الأجهزة'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _LegendRow(
                                          color: const Color(0xFF529438),
                                          label: AppStrings.of(context).tr('متصل ($connectedDevCount)'),
                                          textColor: textColor,
                                        ),
                                        const SizedBox(height: 6),
                                        _LegendRow(
                                          color: const Color(0xFFF59E0B),
                                          label: AppStrings.of(context).tr('غير متصل ($offlineDevCount)'),
                                          textColor: textColor,
                                        ),
                                        const SizedBox(height: 6),
                                        _LegendRow(
                                          color: const Color(0xFFEF4444),
                                          label: AppStrings.of(context).tr('بحاجة لصيانة ($maintDevCount)'),
                                          textColor: textColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _DonutChartWidget(
                                    size: 72,
                                    centerValue: '$totalDevCount',
                                    centerLabel: AppStrings.of(context).tr('جهاز'),
                                    textColor: textColor,
                                    subColor: subColor,
                                    segments: [
                                      _DonutSegment(
                                        value: connectedDevCount.toDouble(),
                                        color: const Color(0xFF529438),
                                      ),
                                      _DonutSegment(
                                        value: offlineDevCount.toDouble(),
                                        color: const Color(0xFFF59E0B),
                                      ),
                                      _DonutSegment(
                                        value: maintDevCount.toDouble(),
                                        color: const Color(0xFFEF4444),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 4. Environmental Readings Card (`متوسط قراءات البيئة`)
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
                              Icons.thermostat_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('متوسط قراءات البيئة'),
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            SizedBox(
                              width: 96,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _LegendRow(
                                    color: const Color(0xFFEF4444),
                                    label: AppStrings.of(context).tr('الحرارة (°C)'),
                                    textColor: textColor,
                                  ),
                                  const SizedBox(height: 8),
                                  _LegendRow(
                                    color: const Color(0xFF3B82F6),
                                    label: AppStrings.of(context).tr('الرطوبة (%)'),
                                    textColor: textColor,
                                  ),
                                  const SizedBox(height: 8),
                                  _LegendRow(
                                    color: const Color(0xFF854D0E),
                                    label: AppStrings.of(context).tr('رطوبة التربة (%)'),
                                    textColor: textColor,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 120,
                                child: CustomPaint(
                                  painter: _EnvironmentChartPainter(
                                    subColor: subColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 5. Detailed Stats Row (`توزيع المنتجات حسب الفئة` & `أعلى الأمراض شيوعًا`)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Right Card: توزيع المنتجات حسب الفئة
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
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
                                    Icons.layers_outlined,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(AppStrings.of(context).tr('توزيع المنتجات حسب الفئة'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelSm.copyWith(
                                        fontSize: 12,
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: topCategories.isEmpty
                                          ? [
                                              _LegendRow(
                                                color: categoryPalette.last,
                                                label: AppStrings.of(context).tr('لا توجد منتجات (0)'),
                                                textColor: subColor,
                                              ),
                                            ]
                                          : [
                                              for (var i = 0;
                                                  i < topCategories.length;
                                                  i++) ...[
                                                if (i > 0)
                                                  const SizedBox(height: 4),
                                                _LegendRow(
                                                  color: categoryPalette[
                                                      i % categoryPalette.length],
                                                  label:
                                                      '${topCategories[i].key} (${topCategories[i].value})',
                                                  textColor: textColor,
                                                ),
                                              ],
                                            ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _DonutChartWidget(
                                    size: 68,
                                    centerValue: '${appState.adminProducts.length}',
                                    centerLabel: AppStrings.of(context).tr('منتج'),
                                    textColor: textColor,
                                    subColor: subColor,
                                    segments: topCategories.isEmpty
                                        ? [
                                            _DonutSegment(
                                              value: 1,
                                              color: categoryPalette.last,
                                            ),
                                          ]
                                        : [
                                            for (var i = 0;
                                                i < topCategories.length;
                                                i++)
                                              _DonutSegment(
                                                value: topCategories[i]
                                                    .value
                                                    .toDouble(),
                                                color: categoryPalette[
                                                    i % categoryPalette.length],
                                              ),
                                          ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Left Card: أعلى الأمراض شيوعًا
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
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
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(AppStrings.of(context).tr('أعلى الأمراض شيوعًا'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelSm.copyWith(
                                        fontSize: 12,
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (topDiseases.isEmpty)
                                Text(AppStrings.of(context).tr('لا توجد إصابات مسجلة بعد'),
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                )
                              else
                                for (var i = 0; i < topDiseases.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 10),
                                  _DiseaseProgressRow(
                                    name: topDiseases[i].key,
                                    fraction: totalDiseaseHits > 0
                                        ? (topDiseases[i].value /
                                              totalDiseaseHits)
                                        : 0.0,
                                    percentLabel: totalDiseaseHits > 0
                                        ? '${((topDiseases[i].value / totalDiseaseHits) * 100).round()}%'
                                        : '0%',
                                    barColor: diseasePalette[
                                        i % diseasePalette.length],
                                    textColor: textColor,
                                  ),
                                ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (appState.adminCustomReports.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppStrings.of(context).tr('التقارير المخصصة المنشأة (${appState.adminCustomReports.length})'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...appState.adminCustomReports.map(
                            (r) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '• ${r.title} (${r.scope})',
                                      style: AppTextStyles.bodySm.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    r.periodLabel,
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // 6. Action Buttons (`إنشاء تقرير مخصص` & `تصدير التقرير`)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('admin_create_custom_report_button'),
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          onPressed: () =>
                              _showCreateCustomReportModal(context),
                          icon: const Icon(Icons.add_box_outlined, size: 18),
                          label: Text(AppStrings.of(context).tr('إنشاء تقرير مخصص')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('admin_export_report_button'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context).tr('جاري تصدير التقرير بصيغة PDF...'),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: Text(AppStrings.of(context).tr('تصدير التقرير')),
                        ),
                      ),
                    ],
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

class _ReportKpiData {
  const _ReportKpiData({
    required this.label,
    required this.farmers,
    required this.farms,
    required this.products,
    required this.diagnoses,
  });

  final String label;
  final int farmers;
  final int farms;
  final int products;
  final int diagnoses;
}

class _ReportKpiColumn extends StatelessWidget {
  const _ReportKpiColumn({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.valueColor,
    required this.label,
    required this.subColor,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final Color valueColor;
  final String label;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: iconColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10.5,
            color: subColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.textColor,
  });

  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DonutSegment {
  const _DonutSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

class _DonutChartWidget extends StatelessWidget {
  const _DonutChartWidget({
    required this.size,
    required this.centerValue,
    required this.centerLabel,
    required this.textColor,
    required this.subColor,
    required this.segments,
  });

  final double size;
  final String centerValue;
  final String centerLabel;
  final Color textColor;
  final Color subColor;
  final List<_DonutSegment> segments;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DonutChartPainter(segments: segments),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerValue,
                style: AppTextStyles.labelLg.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.1,
                ),
              ),
              Text(
                centerLabel,
                style: AppTextStyles.labelSm.copyWith(
                  fontSize: 8.5,
                  color: subColor,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({required this.segments});

  final List<_DonutSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    const strokeWidth = 10.0;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - strokeWidth) / 2,
    );

    double startAngle = -math.pi / 2;
    for (final segment in segments) {
      final sweepAngle = (segment.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) => false;
}

class _DiseaseProgressRow extends StatelessWidget {
  const _DiseaseProgressRow({
    required this.name,
    required this.fraction,
    required this.percentLabel,
    required this.barColor,
    required this.textColor,
  });

  final String name;
  final double fraction;
  final String percentLabel;
  final Color barColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 62,
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 7,
              backgroundColor: AppColors.surfaceContainerHigh,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 28,
          child: Text(
            percentLabel,
            textAlign: TextAlign.end,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10,
              color: textColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _EnvironmentChartPainter extends CustomPainter {
  const _EnvironmentChartPainter({required this.subColor});

  final Color subColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = subColor.withValues(alpha: 0.15)
      ..strokeWidth = 1;

    final chartLeft = 22.0;
    final chartRight = size.width - 6;
    final chartTop = 10.0;
    final chartBottom = size.height - 20.0;
    final chartHeight = chartBottom - chartTop;
    final chartWidth = chartRight - chartLeft;

    for (int i = 0; i <= 4; i++) {
      final y = chartTop + (chartHeight * i / 4);
      canvas.drawLine(Offset(chartLeft, y), Offset(chartRight, y), gridPaint);
    }

    final tempPoints = <double>[0.22, 0.22, 0.12, 0.25, 0.18, 0.17, 0.12];
    final humPoints = <double>[0.45, 0.45, 0.39, 0.49, 0.41, 0.48, 0.45];
    final soilPoints = <double>[0.74, 0.74, 0.74, 0.75, 0.74, 0.74, 0.74];

    void drawSeries(List<double> ratios, Color color) {
      final path = Path();
      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final dotFill = Paint()..color = Colors.white;
      final dotStroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;

      for (int i = 0; i < ratios.length; i++) {
        final x = chartLeft + (chartWidth * i / (ratios.length - 1));
        final y = chartTop + (chartHeight * ratios[i]);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, linePaint);

      for (int i = 0; i < ratios.length; i++) {
        final x = chartLeft + (chartWidth * i / (ratios.length - 1));
        final y = chartTop + (chartHeight * ratios[i]);
        canvas.drawCircle(Offset(x, y), 2.6, dotFill);
        canvas.drawCircle(Offset(x, y), 2.6, dotStroke);
      }
    }

    drawSeries(tempPoints, const Color(0xFFEF4444));
    drawSeries(humPoints, const Color(0xFF3B82F6));
    drawSeries(soilPoints, const Color(0xFF854D0E));
  }

  @override
  bool shouldRepaint(covariant _EnvironmentChartPainter oldDelegate) => false;
}
