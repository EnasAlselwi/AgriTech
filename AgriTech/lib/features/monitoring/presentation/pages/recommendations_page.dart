import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 10: Agricultural Recommendations (`التوصيات الزراعية`) — Faithful implementation of `agritech_7`.
class RecommendationsPage extends StatefulWidget {
  const RecommendationsPage({super.key});

  @override
  State<RecommendationsPage> createState() => _RecommendationsPageState();
}

class _RecommendationsPageState extends State<RecommendationsPage> {
  int _selectedFilterIndex = 0;
  bool _initialized = false;
  // All recommendation cards display their recommended action instructions
  // by default so no agricultural text is hidden or clipped; users can optionally
  // collapse individual cards.
  final Set<String> _collapsedIds = {};
  bool _showCompletedSection = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final appState = AppStateScope.of(context);
        if (appState.currentUser != null && !appState.isSyncingData) {
          appState.refreshFarmMonitoring();
        }
      });
    }
  }

  List<RecommendationModel> _filteredList(List<RecommendationModel> all) {
    return all.where((r) {
      if (_selectedFilterIndex == 1) return r.priority == 'عاجلة';
      if (_selectedFilterIndex == 2) return r.priority == 'متوسطة';
      if (_selectedFilterIndex == 3) return r.priority == 'منخفضة';
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final selectedFarmId = appState.farms.isNotEmpty
        ? appState.farms[appState.selectedFarmIndex].id
        : '';
    final scopedRecs = appState.recommendations
        .where((r) =>
            r.farmId.isEmpty ||
            selectedFarmId.isEmpty ||
            r.farmId == selectedFarmId)
        .toList();
    final activeRecs = scopedRecs.where((r) => !r.isCompleted).toList();
    final completedRecs = scopedRecs.where((r) => r.isCompleted).toList();
    final urgentCount = activeRecs.where((r) => r.priority == 'عاجلة').length;
    final mediumCount = activeRecs.where((r) => r.priority == 'متوسطة').length;
    final lowCount = activeRecs.where((r) => r.priority == 'منخفضة').length;
    final followUpCount = mediumCount + lowCount;
    final filters = [
      AppStrings.tr('الكل (${activeRecs.length})'),
      AppStrings.tr('عاجلة ($urgentCount)'),
      AppStrings.tr('متوسطة ($mediumCount)'),
      AppStrings.tr('منخفضة ($lowCount)'),
    ];
    final items = _filteredList(activeRecs);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final cardBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLowest;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('التوصيات الزراعية'),
              subtitle: AppStrings.tr('إجراءات مقترحة بناءً على قراءات الحساسات'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. ملخص التوصيات ---
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.analytics_outlined,
                                  size: 18,
                                  color: AppColors.primaryContainer,
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppStrings.tr('ملخص التوصيات'),
                                    style: AppTextStyles.labelLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            InkWell(
                              key: const Key('recommendations_refresh_button'),
                              onTap: appState.isSyncingData
                                  ? null
                                  : () => appState.refreshFarmMonitoring(),
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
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
                                    Icon(Icons.refresh, size: 13, color: subColor),
                                    const SizedBox(width: 4),
                                    Text(
                                      appState.isSyncingData
                                          ? AppStrings.tr('جاري التحديث...')
                                          : AppStrings.tr('محدثة من الحساسات'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        fontSize: 10.5,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _RecStatBox(
                                  icon: Icons.warning_amber_rounded,
                                  iconColor: const Color(0xFFB45309),
                                  iconBg: const Color(0xFFFED6A7),
                                  value: '$urgentCount',
                                  label: AppStrings.tr('تتطلب إجراءً'),
                                  borderColor: borderColor,
                                  textColor: textColor,
                                  subColor: subColor,
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: _RecStatBox(
                                  icon: Icons.hourglass_top,
                                  iconColor: AppColors.tertiary,
                                  iconBg: const Color(0xFFC1EEBC),
                                  value: '$followUpCount',
                                  label: AppStrings.tr('قيد المتابعة'),
                                  borderColor: borderColor,
                                  textColor: textColor,
                                  subColor: subColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _RecStatBox(
                                  icon: Icons.check_circle,
                                  iconColor: AppColors.primary,
                                  iconBg: const Color(0xFFB3F496),
                                  value: '${completedRecs.length}',
                                  label: AppStrings.tr('تمت معالجتها'),
                                  borderColor: borderColor,
                                  textColor: textColor,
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

                  // --- 2. Filter Chips ---
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List.generate(filters.length, (idx) {
                        final selected = idx == _selectedFilterIndex;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: ChoiceChip(
                            label: Text(filters[idx]),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: AppColors.primary,
                            backgroundColor: cardBg,
                            side: BorderSide(
                              color: selected ? AppColors.primary : borderColor,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                            labelStyle: AppTextStyles.labelMd.copyWith(
                              color: selected ? Colors.white : textColor,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selectedFilterIndex = idx;
                              });
                            },
                          ),
                        );
                      }),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // --- 3. Recommendation Cards ---
                  if (items.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.verified_outlined,
                            size: 40,
                            color: AppColors.primaryContainer,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            appState.sensors.isEmpty
                                ? AppStrings.tr('بانتظار وصول القراءات')
                                : (appState.agriculturalRulesLoaded &&
                                        appState.activeAgriculturalRulesCount == 0
                                    ? AppStrings.tr('لا توجد قواعد زراعية معتمدة ومفعّلة حالياً')
                                    : AppStrings.tr('لا توجد توصيات مطابقة')),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.labelLg.copyWith(
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            appState.sensors.isEmpty
                                ? AppStrings.tr('لم تصل قراءات حساسات بعد، لذلك لا يمكن توليد توصيات زراعية حالياً.')
                                : (appState.agriculturalRulesLoaded &&
                                        appState.activeAgriculturalRulesCount == 0
                                    ? AppStrings.tr('تم استلام قراءات الحساسات، لكن القواعد الزراعية المرجعية ما زالت بانتظار التحقق المحلي أو معايرة حساس التربة قبل التفعيل.')
                                    : AppStrings.tr('جميع القراءات الحالية ضمن النطاقات المفعّلة في القواعد الزراعية لهذه الفئة.')),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySm.copyWith(
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...items.map((rec) {
                      final isExpanded = !_collapsedIds.contains(rec.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _RecommendationCard(
                          rec: rec,
                          isExpanded: isExpanded,
                          onToggleExpand: () {
                            setState(() {
                              if (isExpanded) {
                                _collapsedIds.add(rec.id);
                              } else {
                                _collapsedIds.remove(rec.id);
                              }
                            });
                          },
                          onCompleteAction: () async {
                            try {
                              await appState.completeRecommendation(rec.id);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    AppStrings.tr('تم توثيق تنفيذ الإجراء: ${rec.title}'),
                                    style: AppTextStyles.bodyMd.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                  backgroundColor: AppColors.inverseSurface,
                                ),
                              );
                            } catch (_) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    AppStrings.tr('تعذر تحديث حالة التوصية في الخادم. يرجى المحاولة مرة أخرى.'),
                                    style: AppTextStyles.bodyMd.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                  backgroundColor: const Color(0xFF991B1B),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    }),

                  // --- 4. تمت معالجتها مؤخرًا (5) ---
                  InkWell(
                    onTap: () {
                      setState(() {
                        _showCompletedSection = !_showCompletedSection;
                      });
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB3F496),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.task_alt,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  AppStrings.tr('تمت معالجتها مؤخرًا (${completedRecs.length})'),
                                  style: AppTextStyles.labelLg.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              Icon(
                                _showCompletedSection
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                color: subColor,
                              ),
                            ],
                          ),
                          if (_showCompletedSection) ...[
                            const Divider(height: 20),
                            if (completedRecs.isEmpty)
                              Text(
                                AppStrings.tr('لا توجد توصيات مكتملة بعد.'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              )
                            else
                              ...completedRecs.map(
                                (r) => _CompletedRecItem(rec: r),
                              ),
                          ],
                        ],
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

class _RecStatBox extends StatelessWidget {
  const _RecStatBox({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.value,
    required this.label,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String value;
  final String label;
  final Color borderColor;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyles.headlineSm.copyWith(
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 11,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.rec,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onCompleteAction,
  });

  final RecommendationModel rec;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onCompleteAction;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final isUrgent = rec.priority == 'عاجلة';

    IconData categoryIcon;
    Color iconBg;
    Color iconColor;
    switch (rec.categoryType) {
      case 'water':
        categoryIcon = Icons.water_drop_outlined;
        iconBg = const Color(0xFFFDE8E8);
        iconColor = const Color(0xFF991B1B);
      case 'fertilizer':
        categoryIcon = Icons.science_outlined;
        iconBg = const Color(0xFFFED6A7);
        iconColor = const Color(0xFF795B36);
      default:
        categoryIcon = Icons.air;
        iconBg = const Color(0xFFFDE8E8);
        iconColor = const Color(0xFF991B1B);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.onSurface : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.onSurfaceVariant : AppColors.borderOutline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(categoryIcon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.tr(rec.title),
                      softWrap: true,
                      style: AppTextStyles.labelLg.copyWith(
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _RecMetaWrap(
                      rec: rec,
                      subColor: subColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isUrgent
                      ? const Color(0xFFFDE8E8)
                      : const Color(0xFFFED6A7),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  AppStrings.tr(rec.priority),
                  style: AppTextStyles.labelSm.copyWith(
                    color: isUrgent
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF795B36),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Metric Box — natural multi-line wrapping with zero text clipping
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.inverseSurface
                  : AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.sensors,
                      size: 16,
                      color: AppColors.primaryContainer,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        AppStrings.tr(rec.metricTitle),
                        softWrap: true,
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        rec.metricValue,
                        style: AppTextStyles.labelMd.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isUrgent
                              ? const Color(0xFF991B1B)
                              : AppColors.secondary,
                        ),
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        AppStrings.tr(rec.metricTarget),
                        softWrap: true,
                        style: AppTextStyles.labelSm.copyWith(color: subColor),
                      ),
                    ),
                    if (rec.conditionLabel.isNotEmpty)
                      Text(
                        '• ${AppStrings.tr(rec.conditionLabel)}',
                        softWrap: true,
                        style: AppTextStyles.labelSm.copyWith(
                          color: isUrgent
                              ? const Color(0xFF991B1B)
                              : const Color(0xFF795B36),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (isExpanded) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.inverseSurface
                    : AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rec.diagnosisText.trim().isNotEmpty &&
                      rec.diagnosisText.trim() != rec.actionText.trim()) ...[
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.primaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            AppStrings.tr('التشخيص الزراعي:'),
                            style: AppTextStyles.labelMd.copyWith(
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppStrings.tr(rec.diagnosisText),
                      softWrap: true,
                      style: AppTextStyles.bodySm.copyWith(
                        color: subColor,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      const Icon(
                        Icons.task_alt,
                        size: 16,
                        color: AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          AppStrings.tr('الإجراء الموصى به:'),
                          style: AppTextStyles.labelMd.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.tr(rec.actionText),
                    softWrap: true,
                    style: AppTextStyles.bodySm.copyWith(
                      color: subColor,
                      height: 1.55,
                    ),
                  ),
                  if (rec.sourceLabel.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${AppStrings.tr('المصدر العلمي:')} ${rec.sourceLabel}',
                      softWrap: true,
                      style: AppTextStyles.labelSm.copyWith(
                        color: subColor,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: rec.isCompleted ? null : onCompleteAction,
                    icon: Icon(
                      rec.isCompleted
                          ? Icons.check_circle
                          : Icons.play_arrow_outlined,
                      size: 18,
                    ),
                    label: Text(
                      rec.isCompleted
                          ? AppStrings.tr('تم توثيق التنفيذ')
                          : AppStrings.tr(rec.actionButtonLabel),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Expandable Toggle Button: إخفاء التفاصيل / عرض التفاصيل والإجراء
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.inverseSurface
                    : AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? AppColors.onSurfaceVariant
                      : AppColors.borderOutline,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isExpanded ? AppStrings.tr('إخفاء التفاصيل') : AppStrings.tr('عرض التفاصيل والإجراء'),
                    style: AppTextStyles.labelMd.copyWith(
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: subColor,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecMetaWrap extends StatelessWidget {
  const _RecMetaWrap({required this.rec, required this.subColor});

  final RecommendationModel rec;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.bodySm.copyWith(color: subColor, height: 1.35);
    if (rec.fieldName.isEmpty &&
        rec.sensorSerial.isEmpty &&
        rec.readingTimestamp.isEmpty) {
      return Text(
        AppStrings.tr(rec.sectorAndTime),
        softWrap: true,
        style: style,
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (rec.fieldName.isNotEmpty)
          Text(rec.fieldName, softWrap: true, style: style),
        if (rec.sensorSerial.isNotEmpty)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(rec.sensorSerial, softWrap: true, style: style),
          ),
        if (rec.readingTimestamp.isNotEmpty)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(rec.readingTimestamp, softWrap: true, style: style),
          ),
      ],
    );
  }
}

class _CompletedRecItem extends StatelessWidget {
  const _CompletedRecItem({required this.rec});

  final RecommendationModel rec;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final softBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLow;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;
    final hasDistinctDiagnosis = rec.diagnosisText.trim().isNotEmpty &&
        rec.diagnosisText.trim() != rec.actionText.trim();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.check_circle,
                  size: 18,
                  color: AppColors.primaryContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.tr(rec.title),
                      softWrap: true,
                      style: AppTextStyles.labelMd.copyWith(
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _RecMetaWrap(rec: rec, subColor: subColor),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFB3F496),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  AppStrings.tr('مكتملة'),
                  style: AppTextStyles.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                AppStrings.tr(rec.metricTitle),
                softWrap: true,
                style: AppTextStyles.labelSm.copyWith(color: subColor),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  rec.metricValue,
                  style: AppTextStyles.labelSm.copyWith(
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  AppStrings.tr(rec.metricTarget),
                  softWrap: true,
                  style: AppTextStyles.labelSm.copyWith(color: subColor),
                ),
              ),
              if (rec.conditionLabel.isNotEmpty)
                Text(
                  '• ${AppStrings.tr(rec.conditionLabel)}',
                  softWrap: true,
                  style: AppTextStyles.labelSm.copyWith(color: subColor),
                ),
            ],
          ),
          if (hasDistinctDiagnosis) ...[
            const SizedBox(height: 6),
            Text(
              '${AppStrings.tr('التشخيص الزراعي:')} ${AppStrings.tr(rec.diagnosisText)}',
              softWrap: true,
              style: AppTextStyles.bodySm.copyWith(
                color: subColor,
                height: 1.45,
              ),
            ),
          ],
          if (rec.actionText.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${AppStrings.tr('الإجراء الموصى به:')} ${AppStrings.tr(rec.actionText)}',
              softWrap: true,
              style: AppTextStyles.bodySm.copyWith(
                color: textColor,
                height: 1.45,
              ),
            ),
          ],
          if (rec.sourceLabel.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${AppStrings.tr('المصدر العلمي:')} ${rec.sourceLabel}',
              softWrap: true,
              style: AppTextStyles.labelSm.copyWith(
                color: subColor,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
