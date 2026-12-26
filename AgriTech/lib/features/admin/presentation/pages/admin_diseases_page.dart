import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 3: Plant Disease Management (`إدارة أمراض النباتات`).
class AdminDiseasesPage extends StatefulWidget {
  const AdminDiseasesPage({super.key});

  @override
  State<AdminDiseasesPage> createState() => _AdminDiseasesPageState();
}

class _AdminDiseasesPageState extends State<AdminDiseasesPage> {
  String _selectedSeverity = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddDiseaseModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final nameCtrl = TextEditingController();
    final sciCtrl = TextEditingController();
    final symptomsCtrl = TextEditingController();
    final incCtrl = TextEditingController(text: AppStrings.tr('7 - 12 يوماً'));
    String category = 'فطري';
    String severity = 'عالي الخطورة';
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
              textDirection: AppStrings.of(context).textDirection,
              child: Padding(
                key: const Key('admin_add_disease_modal'),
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
                            AppStrings.tr('إضافة مرض نباتي جديد'),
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
                      Text(
                        AppStrings.tr('اسم المرض (بالعربية)'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_disease_name_field'),
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('مثال: عفن الجذور الفيوزاريومي'),
                          errorText: errorMsg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.tr('الاسم العلمي'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: sciCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Fusarium oxysporum',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: category,
                              items: ['فطري', 'حشري', 'نقص عناصر']
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(AppStrings.tr(c)),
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
                              value: severity,
                              items: ['عالي الخطورة', 'متوسط', 'منخفض']
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(AppStrings.tr(s)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => severity = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('الأعراض والمؤشرات الحقلية'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: symptomsCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('اكتب وصف الأعراض المميزة على الأوراق...'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_disease_btn'),
                              onPressed: () {
                                if (nameCtrl.text.trim().isEmpty) {
                                  setSheetState(() {
                                    errorMsg = AppStrings.tr('يرجى إدخال اسم المرض');
                                  });
                                  return;
                                }
                                appState.addAdminDisease(
                                  nameAr: nameCtrl.text.trim(),
                                  scientificName: sciCtrl.text.trim().isEmpty
                                      ? 'Coffea Pathogen'
                                      : sciCtrl.text.trim(),
                                  category: category,
                                  severity: severity,
                                  symptoms: symptomsCtrl.text.trim().isEmpty
                                      ? AppStrings.tr('أعراض مرضية مسجلة في قاعدة بيانات التشخيص.')
                                      : symptomsCtrl.text.trim(),
                                  incubationPeriod: incCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppStrings.tr('تمت إضافة المرض النباتي إلى قاعدة البيانات بنجاح'),
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.tr('حفظ المرض')),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: Text(AppStrings.tr('إلغاء')),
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

  Future<void> _confirmDeleteDisease(
    BuildContext context,
    AdminDiseaseModel disease,
  ) async {
    final appState = AppStateScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: AlertDialog(
            title: Text(AppStrings.tr('تأكيد حذف المرض')),
            content: Text(
              AppStrings.tr('هل أنت متأكد من حذف "${disease.nameAr}" من سجل الأمراض؟'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(AppStrings.tr('إلغاء')),
              ),
              TextButton(
                onPressed: () {
                  appState.deleteAdminDisease(disease.id);
                  Navigator.of(dialogCtx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(AppStrings.tr('تم حذف ${disease.nameAr}'))),
                  );
                },
                child: Text(
                  AppStrings.tr('حذف'),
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
    final filtered = appState.adminDiseases.where((d) {
      if (_selectedSeverity != 'all' && d.severity != _selectedSeverity) {
        return false;
      }
      if (query.isNotEmpty) {
        return d.nameAr.toLowerCase().contains(query) ||
            d.scientificName.toLowerCase().contains(query) ||
            d.category.toLowerCase().contains(query);
      }
      return true;
    }).toList();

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
              title: AppStrings.tr('إدارة أمراض النباتات'),
              subtitle:
                  AppStrings.tr('إدارة قاعدة بيانات أمراض البن والأعراض ومؤشرات التشخيص'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    key: const Key('admin_open_add_disease_btn'),
                    onPressed: () => _showAddDiseaseModal(context),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: Text(AppStrings.tr('إضافة مرض نباتي جديد')),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin_diseases_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('ابحث باسم المرض أو الاسم العلمي...'),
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
                          (AppStrings.tr('عالي الخطورة'), AppStrings.tr('عالي الخطورة')),
                          (AppStrings.tr('متوسط'), AppStrings.tr('متوسط')),
                          (AppStrings.tr('منخفض'), AppStrings.tr('منخفض')),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text(item.$2),
                              selected: _selectedSeverity == item.$1,
                              selectedColor: AppColors.primaryContainer,
                              labelStyle: AppTextStyles.labelSm.copyWith(
                                color: _selectedSeverity == item.$1
                                    ? Colors.white
                                    : textColor,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedSeverity = item.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...filtered.map(
                    (disease) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.asset(
                                    disease.thumbnailAsset,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        disease.nameAr,
                                        style: AppTextStyles.labelLg.copyWith(
                                          color: textColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          disease.scientificName,
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  disease.severity ==
                                                      'عالي الخطورة'
                                                  ? const Color(0xFFFEE2E2)
                                                  : const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              AppStrings.tr(disease.severity),
                                              style: AppTextStyles.labelSm
                                                  .copyWith(
                                                    fontSize: 10,
                                                    color:
                                                        disease.severity ==
                                                            'عالي الخطورة'
                                                        ? AppColors.error
                                                        : const Color(
                                                            0xFFB45309,
                                                          ),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          Text(
                                            AppStrings.tr('تصنيف: ${disease.category} • الحضانة: ${disease.incubationPeriod}'),
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  fontSize: 10,
                                                  color: subColor,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      _confirmDeleteDisease(context, disease),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.error,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              disease.symptoms,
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
