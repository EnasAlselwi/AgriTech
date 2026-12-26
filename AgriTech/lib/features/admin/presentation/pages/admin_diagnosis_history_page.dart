import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 7: General Diagnosis History (`سجل التشخيصات العام`).
class AdminDiagnosisHistoryPage extends StatefulWidget {
  const AdminDiagnosisHistoryPage({super.key});

  @override
  State<AdminDiagnosisHistoryPage> createState() =>
      _AdminDiagnosisHistoryPageState();
}

class _AdminDiagnosisHistoryPageState extends State<AdminDiagnosisHistoryPage> {
  String _selectedStatus =
      'all'; // 'all' | 'healthy' | 'confirmed' | 'followup'
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showDiagnosisReviewModal(
    BuildContext context,
    AdminDiagnosisLogModel log,
  ) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final noteCtrl = TextEditingController(text: log.adminNote);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Padding(
            key: const Key('admin_diagnosis_review_sheet'),
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppStrings.tr('مراجعة التشخيص ${log.code}'),
                        style: AppTextStyles.headlineSm.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close, size: 20),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          log.thumbnailAsset,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.tr(log.diseaseName),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              AppStrings.tr('المزارع: ${log.farmerName} • ${log.farmName}'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: subColor,
                              ),
                            ),
                            Text(
                              AppStrings.tr('نسبة الثقة: ${log.confidencePercent}% • ${log.dateText}'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14),
                  Text(
                    AppStrings.tr('ملاحظة المهندس / مسؤول النظام للمزارع'),
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('أضف توجيهات فنية للمزارع...'),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          key: const Key('admin_verify_diagnosis_btn'),
                          onPressed: () {
                            appState.verifyAdminDiagnosisLog(
                              log.id,
                              adminNote: noteCtrl.text,
                            );
                            Navigator.of(sheetContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppStrings.tr('تم اعتماد نتيجة التشخيص ${log.code} وحفظ الملاحظة الفنية'),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.verified_outlined, size: 18),
                          label: Text(AppStrings.tr('اعتماد التشخيص وحفظ الملاحظة')),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: Text(AppStrings.tr('إغلاق')),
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

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = appState.adminDiagnosisLogs.where((d) {
      if (_selectedStatus != 'all' && d.statusType != _selectedStatus) {
        return false;
      }
      if (query.isNotEmpty) {
        return d.diseaseName.toLowerCase().contains(query) ||
            d.farmerName.toLowerCase().contains(query) ||
            d.farmName.toLowerCase().contains(query) ||
            d.code.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    final totalDiagnoses = appState.adminDiagnosisLogs.length;
    final healthyDiagnoses = appState.adminDiagnosisLogs
        .where((d) => d.statusType == 'healthy')
        .length;
    final infectedDiagnoses = appState.adminDiagnosisLogs
        .where((d) => d.statusType == 'confirmed')
        .length;
    final followUpDiagnoses = appState.adminDiagnosisLogs
        .where((d) => d.statusType != 'healthy' && d.statusType != 'confirmed')
        .length;

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.home,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('سجل التشخيصات العام'),
              subtitle: AppStrings.tr('متابعة ومراجعة جميع عمليات تشخيص الأمراض عبر المنصة'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Summary Metrics Row
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _DiagCol(
                              value: '$totalDiagnoses',
                              label: AppStrings.tr('إجمالي التشخيصات'),
                              color: AppColors.primary,
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _DiagCol(
                              value: '$healthyDiagnoses',
                              label: AppStrings.tr('سليم'),
                              color: const Color(0xFF059669),
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _DiagCol(
                              value: '$infectedDiagnoses',
                              label: AppStrings.tr('إصابة مؤكدة'),
                              color: AppColors.error,
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _DiagCol(
                              value: '$followUpDiagnoses',
                              label: AppStrings.tr('قيد المتابعة'),
                              color: const Color(0xFFD97706),
                              subColor: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextField(
                    key: const Key('admin_diagnosis_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('ابحث برقم التشخيص أو المرض أو اسم المزرعة...'),
                      prefixIcon: Icon(Icons.search, size: 18),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in [
                          ('all', AppStrings.tr('الكل')),
                          ('confirmed', AppStrings.tr('إصابة مؤكدة')),
                          ('followup', AppStrings.tr('قيد المتابعة')),
                          ('healthy', AppStrings.tr('سليم')),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text(item.$2),
                              selected: _selectedStatus == item.$1,
                              selectedColor: AppColors.primaryContainer,
                              labelStyle: AppTextStyles.labelSm.copyWith(
                                color: _selectedStatus == item.$1
                                    ? Colors.white
                                    : textColor,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedStatus = item.$1),
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  ...filtered.map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                log.thumbnailAsset,
                                width: 58,
                                height: 58,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            log.code,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.labelSm.copyWith(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          AppStrings.tr(log.diseaseName),
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.labelLg.copyWith(
                                            color: textColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${log.farmerName} • ${log.farmName}',
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    AppStrings.tr('دقة النموذج: ${log.confidencePercent}% • ${log.dateText}'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10,
                                      color: subColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: log.statusType == 'healthy'
                                        ? const Color(0xFFE8F6E8)
                                        : (log.statusType == 'followup'
                                              ? const Color(0xFFFFF4E5)
                                              : const Color(0xFFFEE2E2)),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    AppStrings.tr(log.statusLabel),
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10,
                                      color: log.statusType == 'healthy'
                                          ? const Color(0xFF227113)
                                          : (log.statusType == 'followup'
                                                ? const Color(0xFFD97706)
                                                : AppColors.error),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  key: Key('admin_diag_review_btn_${log.id}'),
                                  onTap: () =>
                                      _showDiagnosisReviewModal(context, log),
                                  borderRadius: BorderRadius.circular(99),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      log.isVerifiedByAdmin
                                          ? AppStrings.tr('معتمد ✓')
                                          : AppStrings.tr('مراجعة'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        fontSize: 10,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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

class _DiagCol extends StatelessWidget {
  const _DiagCol({
    required this.value,
    required this.label,
    required this.color,
    required this.subColor,
  });

  final String value;
  final String label;
  final Color color;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 18,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10,
            color: subColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
