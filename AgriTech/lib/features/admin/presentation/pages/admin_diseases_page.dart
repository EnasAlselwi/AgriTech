import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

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
    final incCtrl = TextEditingController(text: '7 - 12 يوماً');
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
              textDirection: TextDirection.rtl,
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
                            'إضافة مرض نباتي جديد',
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
                        'اسم المرض (بالعربية)',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_disease_name_field'),
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: 'مثال: عفن الجذور الفيوزاريومي',
                          errorText: errorMsg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'الاسم العلمي',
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
                              items: const ['فطري', 'حشري', 'نقص عناصر']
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
                              value: severity,
                              items: const ['عالي الخطورة', 'متوسط', 'منخفض']
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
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
                      const SizedBox(height: 12),
                      Text(
                        'الأعراض والمؤشرات الحقلية',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: symptomsCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'اكتب وصف الأعراض المميزة على الأوراق...',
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
                                    errorMsg = 'يرجى إدخال اسم المرض';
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
                                      ? 'أعراض مرضية مسجلة في قاعدة بيانات التشخيص.'
                                      : symptomsCtrl.text.trim(),
                                  incubationPeriod: incCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'تمت إضافة المرض النباتي إلى قاعدة البيانات بنجاح',
                                    ),
                                  ),
                                );
                              },
                              child: const Text('حفظ المرض'),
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

  Future<void> _confirmDeleteDisease(
    BuildContext context,
    AdminDiseaseModel disease,
  ) async {
    final appState = AppStateScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تأكيد حذف المرض'),
            content: Text(
              'هل أنت متأكد من حذف "${disease.nameAr}" من سجل الأمراض؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () {
                  appState.deleteAdminDisease(disease.id);
                  Navigator.of(dialogCtx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تم حذف ${disease.nameAr}')),
                  );
                },
                child: const Text(
                  'حذف',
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
              title: 'إدارة أمراض النباتات',
              subtitle:
                  'إدارة قاعدة بيانات أمراض البن والأعراض ومؤشرات التشخيص',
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
                    label: const Text('إضافة مرض نباتي جديد'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin_diseases_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم المرض أو الاسم العلمي...',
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
                          ('عالي الخطورة', 'عالي الخطورة'),
                          ('متوسط', 'متوسط'),
                          ('منخفض', 'منخفض'),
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
                                      Row(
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
                                              disease.severity,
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
                                          const SizedBox(width: 6),
                                          Text(
                                            'تصنيف: ${disease.category} • الحضانة: ${disease.incubationPeriod}',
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
