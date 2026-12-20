import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Admin Screen 5: Agricultural Rules and Recommendations Management
/// (`إدارة القواعد والتوصيات الزراعية`).
class AdminRulesPage extends StatefulWidget {
  const AdminRulesPage({super.key});

  @override
  State<AdminRulesPage> createState() => _AdminRulesPageState();
}

class _AdminRulesPageState extends State<AdminRulesPage> {
  String _selectedCategory = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddRuleModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final titleCtrl = TextEditingController();
    final minCtrl = TextEditingController(text: '25');
    final maxCtrl = TextEditingController(text: '45');
    final recCtrl = TextEditingController();
    String category = 'الري والرطوبة';
    String parameter = 'soil_humidity';
    String priority = 'عاجلة';
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                key: const Key('admin_add_rule_modal'),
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
                            'إضافة قاعدة وتوصية زراعية',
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
                      TextField(
                        key: const Key('admin_rule_title_field'),
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          labelText: 'عنوان القاعدة الزراعية',
                          hintText:
                              'مثال: قاعدة ري المدرجات عند انخفاض الرطوبة',
                          errorText: errorMsg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: parameter,
                        decoration: const InputDecoration(
                          labelText: 'المؤشر المقاس (Metric)',
                        ),
                        items: const [
                          ('soil_humidity', 'رطوبة التربة (%)'),
                          ('temperature', 'درجة الحرارة (°C)'),
                          ('air_humidity', 'رطوبة الهواء (%)'),
                        ]
                            .map(
                              (m) => DropdownMenuItem(
                                value: m.$1,
                                child: Text(m.$2),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() {
                              parameter = v;
                              category = v == 'temperature'
                                  ? 'المناخ والحرارة'
                                  : 'الري والرطوبة';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: category,
                              items:
                                  const [
                                        'الري والرطوبة',
                                        'المناخ والحرارة',
                                        'التسميد والوقاية',
                                      ]
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c,
                                          child: Text(c),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => category = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: priority,
                              items: const ['عاجلة', 'متوسطة', 'وقائية']
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => priority = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: parameter,
                        decoration: const InputDecoration(
                          labelText: 'المؤشر المقاس (Metric)',
                        ),
                        items: const [
                          ('soil_humidity', 'رطوبة التربة (%)'),
                          ('temperature', 'درجة الحرارة (°C)'),
                          ('air_humidity', 'رطوبة الهواء (%)'),
                        ]
                            .map(
                              (m) => DropdownMenuItem(
                                value: m.$1,
                                child: Text(m.$2),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() {
                              parameter = v;
                              category = v == 'temperature'
                                  ? 'المناخ والحرارة'
                                  : 'الري والرطوبة';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: minCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الحد الأدنى',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: maxCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الحد الأعلى',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: recCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'نص التوصية التلقائية للمزارع',
                          hintText: 'اكتب الإجراء الزراعي المقترح...',
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_rule_btn'),
                              onPressed: () {
                                if (titleCtrl.text.trim().isEmpty) {
                                  setSheetState(() {
                                    errorMsg = 'يرجى إدخال عنوان القاعدة';
                                  });
                                  return;
                                }
                                appState.addAdminRule(
                                  title: titleCtrl.text.trim(),
                                  sensorCategory: category,
                                  parameterName: parameter,
                                  minThreshold:
                                      double.tryParse(minCtrl.text) ?? 25,
                                  maxThreshold:
                                      double.tryParse(maxCtrl.text) ?? 45,
                                  unit: category == 'المناخ والحرارة'
                                      ? '°C'
                                      : '%',
                                  priority: priority,
                                  recommendationText:
                                      recCtrl.text.trim().isEmpty
                                      ? 'تطبيق الإجراء الزراعي الموصى به وفق قراءة الحساس.'
                                      : recCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'تمت إضافة القاعدة الزراعية وتفعيلها بنجاح',
                                    ),
                                  ),
                                );
                              },
                              child: const Text('حفظ القاعدة'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: const Text('إلغاء'),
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

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = appState.adminRules.where((r) {
      if (_selectedCategory != 'all' && r.sensorCategory != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        return r.title.toLowerCase().contains(query) ||
            r.code.toLowerCase().contains(query) ||
            r.parameterName.toLowerCase().contains(query);
      }
      return true;
    }).toList();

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
              title: 'إدارة القواعد والتوصيات',
              subtitle: 'ضبط عتبات الحساسات وقواعد التوصيات الزراعية التلقائية',
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    key: const Key('admin_open_add_rule_btn'),
                    onPressed: () => _showAddRuleModal(context),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: const Text('إضافة قاعدة زراعية جديدة'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin_rules_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'ابحث برمز القاعدة أو عنوانها أو نوع الحساس...',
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
                        for (final item in const [
                          ('all', 'الكل'),
                          ('الري والرطوبة', 'الري والرطوبة'),
                          ('المناخ والحرارة', 'المناخ والحرارة'),
                          ('التسميد والوقاية', 'التسميد والوقاية'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text(item.$2),
                              selected: _selectedCategory == item.$1,
                              selectedColor: AppColors.primaryContainer,
                              labelStyle: AppTextStyles.labelSm.copyWith(
                                color: _selectedCategory == item.$1
                                    ? Colors.white
                                    : textColor,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = item.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...filtered.map(
                    (rule) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.badgeSoftGreen,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            rule.code,
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color: AppColors.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          rule.title,
                                          style: AppTextStyles.labelLg.copyWith(
                                            color: textColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.error,
                                    size: 20,
                                  ),
                                  tooltip: 'حذف القاعدة',
                                  onPressed: () =>
                                      appState.deleteAdminRule(rule.id),
                                ),
                                Switch(
                                  value: rule.isActive,
                                  activeTrackColor: AppColors.primaryContainer,
                                  onChanged: (_) =>
                                      appState.toggleAdminRuleActive(rule.id),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'المؤشر: ${rule.parameterName} • النطاق المعتمد: (${rule.rangeLabel}) • الأولوية: ${rule.priority}',
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              rule.recommendationText,
                              style: AppTextStyles.bodySm.copyWith(
                                fontSize: 11.5,
                                color: subColor,
                              ),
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
