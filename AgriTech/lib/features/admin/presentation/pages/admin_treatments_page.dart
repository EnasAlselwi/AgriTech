import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 4: Treatment Management (`إدارة المعالجات / العلاجات`).
class AdminTreatmentsPage extends StatefulWidget {
  const AdminTreatmentsPage({super.key});

  @override
  State<AdminTreatmentsPage> createState() => _AdminTreatmentsPageState();
}

class _AdminTreatmentsPageState extends State<AdminTreatmentsPage> {
  String _selectedType = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddTreatmentModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final titleCtrl = TextEditingController();
    final dosageCtrl = TextEditingController();
    final methodCtrl = TextEditingController();
    final safetyCtrl = TextEditingController(text: '7 أيام قبل الحصاد');
    String selectedDisease = appState.adminDiseases.isNotEmpty
        ? appState.adminDiseases.first.nameAr
        : 'صدأ أوراق البن';
    String selectedType = 'عضوي / حيوي';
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
              textDirection: Directionality.of(context),
              child: Padding(
                key: const Key('admin_add_treatment_modal'),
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
                          Text(AppStrings.of(context).tr('إضافة بروتوكول معالجة جديد'),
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
                      Text(AppStrings.of(context).tr('عنوان المعالجة'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_treatment_title_field'),
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('مثال: رش مستخلص الثوم والنيم الوقائي'),
                          errorText: errorMsg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedDisease,
                              items: appState.adminDiseases
                                  .map(
                                    (d) => DropdownMenuItem(
                                      value: d.nameAr,
                                      child: Text(
                                        d.nameAr,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => selectedDisease = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedType,
                              items:
                                  const ['عضوي / حيوي', 'وقائي', 'كيميائي مرخص']
                                      .map(
                                        (t) => DropdownMenuItem(value: t, child: Text(AppStrings.of(context).tr(t)),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => selectedType = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('الجرعة الموصى بها'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: dosageCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('مثال: 3 مل لكل لتر ماء'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('طريقة التطبيق الميداني'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: methodCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('اشرح خطوات الرش أو الإضافة مع الري...'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_treatment_btn'),
                              onPressed: () {
                                if (titleCtrl.text.trim().isEmpty) {
                                  setSheetState(() {
                                    errorMsg = AppStrings.of(context).tr('يرجى إدخال عنوان المعالجة');
                                  });
                                  return;
                                }
                                appState.addAdminTreatment(
                                  title: titleCtrl.text.trim(),
                                  targetDiseaseName: selectedDisease,
                                  type: selectedType,
                                  dosage: dosageCtrl.text.trim().isEmpty
                                      ? '2.5 جم / لتر ماء'
                                      : dosageCtrl.text.trim(),
                                  applicationMethod:
                                      methodCtrl.text.trim().isEmpty
                                      ? 'تطبيق ورقي منتظم وفق إرشادات المهندس الزراعي.'
                                      : methodCtrl.text.trim(),
                                  safetyInterval: safetyCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppStrings.of(context).tr('تمت إضافة بروتوكول المعالجة بنجاح'),
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.of(context).tr('حفظ المعالجة')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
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

  Future<void> _confirmDeleteTreatment(
    BuildContext context,
    AdminTreatmentModel item,
  ) async {
    final appState = AppStateScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: Directionality.of(context),
          child: AlertDialog(
            title: Text(AppStrings.of(context).tr('تأكيد حذف المعالجة')),
            content: Text('هل أنت متأكد من حذف "${item.title}"؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(AppStrings.of(context).tr('إلغاء')),
              ),
              TextButton(
                onPressed: () {
                  appState.deleteAdminTreatment(item.id);
                  Navigator.of(dialogCtx).pop();
                },
                child: Text(AppStrings.of(context).tr('حذف'),
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ],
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
    final filtered = appState.adminTreatments.where((t) {
      if (_selectedType != 'all' && t.type != _selectedType) {
        return false;
      }
      if (query.isNotEmpty) {
        return t.title.toLowerCase().contains(query) ||
            t.targetDiseaseName.toLowerCase().contains(query);
      }
      return true;
    }).toList();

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
              title: AppStrings.of(context).tr('إدارة المعالجات'),
              subtitle: AppStrings.of(context).tr('إدارة البروتوكولات العلاجية والوقائية المعتمدة لأمراض النباتات'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    key: const Key('admin_open_add_treatment_btn'),
                    onPressed: () => _showAddTreatmentModal(context),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: Text(AppStrings.of(context).tr('إضافة معالجة جديدة')),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin_treatments_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.of(context).tr('ابحث باسم المعالجة أو المرض المستهدف...'),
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
                          ('عضوي / حيوي', 'عضوي / حيوي'),
                          ('وقائي', 'وقائي'),
                          ('كيميائي مرخص', 'كيميائي مرخص'),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              label: Text(AppStrings.of(context).tr(item.$2)),
                              selected: _selectedType == item.$1,
                              selectedColor: AppColors.primaryContainer,
                              labelStyle: AppTextStyles.labelSm.copyWith(
                                color: _selectedType == item.$1
                                    ? Colors.white
                                    : textColor,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedType = item.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...filtered.map(
                    (item) => Padding(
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
                                  child: Text(
                                    item.title,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.badgeSoftGreen,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    item.type,
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      _confirmDeleteTreatment(context, item),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.error,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(AppStrings.of(context).tr('المرض المستهدف: ${item.targetDiseaseName} • الجرعة: ${item.dosage}'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.applicationMethod,
                              style: AppTextStyles.bodySm.copyWith(
                                fontSize: 11.5,
                                color: subColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(AppStrings.of(context).tr('فترة الأمان: ${item.safetyInterval}'),
                              style: AppTextStyles.labelSm.copyWith(
                                fontSize: 10.5,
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
