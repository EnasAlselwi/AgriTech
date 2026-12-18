import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 6: Agricultural Content and References Management
/// (`إدارة المحتوى والمراجع الزراعية`).
class AdminContentPage extends StatefulWidget {
  const AdminContentPage({super.key});

  @override
  State<AdminContentPage> createState() => _AdminContentPageState();
}

class _AdminContentPageState extends State<AdminContentPage> {
  String _selectedCategory = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddContentModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final titleCtrl = TextEditingController();
    final sourceCtrl = TextEditingController(
      text: 'وحدة الإرشاد الزراعي - AgriTech',
    );
    final summaryCtrl = TextEditingController();
    String category = 'دليل زراعي';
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
                key: const Key('admin_add_content_modal'),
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
                          Expanded(
                            child: Text(
                              AppStrings.of(context).tr('إضافة مرجع أو محتوى إرشادي'),
                              style: AppTextStyles.headlineSm.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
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
                        key: const Key('admin_content_title_field'),
                        controller: titleCtrl,
                        decoration: InputDecoration(
                          labelText: AppStrings.of(context).tr('عنوان المرجع أو الدليل'),
                          errorText: errorMsg,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: category,
                        items: const ['دليل زراعي', 'مرجع علمي', 'نشرة موسمية']
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  AppStrings.of(context).tr(c),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setSheetState(() => category = v);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: sourceCtrl,
                        decoration: InputDecoration(
                          labelText: AppStrings.of(context).tr('الجهة المصدرة / المؤلف'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: summaryCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: AppStrings.of(context).tr('ملخص المحتوى الإرشادي'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_content_btn'),
                              onPressed: () {
                                if (titleCtrl.text.trim().isEmpty) {
                                  setSheetState(() {
                                    errorMsg = AppStrings.of(context).tr('يرجى إدخال عنوان المرجع');
                                  });
                                  return;
                                }
                                appState.addAdminContentReference(
                                  title: titleCtrl.text.trim(),
                                  category: category,
                                  authorOrSource: sourceCtrl.text.trim(),
                                  summary: summaryCtrl.text.trim().isEmpty
                                      ? 'محتوى إرشادي معتمد لمزارعي البن اليمني.'
                                      : summaryCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppStrings.of(context).tr('تم نشر المرجع الزراعي بنجاح'),
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.of(context).tr('نشر المرجع')),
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
    final filtered = appState.adminContentReferences.where((c) {
      if (_selectedCategory != 'all' && c.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        return c.title.toLowerCase().contains(query) ||
            c.authorOrSource.toLowerCase().contains(query);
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
              title: AppStrings.of(context).tr('إدارة المحتوى والمراجع'),
              subtitle: AppStrings.of(context).tr('إدارة الأدلة الإرشادية والمراجع العلمية لمزارعي البن'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    key: const Key('admin_open_add_content_btn'),
                    onPressed: () => _showAddContentModal(context),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: Text(AppStrings.of(context).tr('إضافة مرجع أو محتوى إرشادي')),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin_content_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.of(context).tr('ابحث بعنوان الدليل أو جهة الإصدار...'),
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
                          ('دليل زراعي', 'دليل زراعي'),
                          ('مرجع علمي', 'مرجع علمي'),
                          ('نشرة موسمية', 'نشرة موسمية'),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              label: Text(AppStrings.of(context).tr(item.$2)),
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
                    (refItem) => Padding(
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
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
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
                                    refItem.category,
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        onPressed: () =>
                                            appState.toggleAdminContentPublished(
                                              refItem.id,
                                            ),
                                        child: Text(
                                          refItem.isPublished
                                              ? AppStrings.of(context).tr(
                                                  'منشور (إيقاف)',
                                                )
                                              : AppStrings.of(context).tr(
                                                  'مسودة (نشر)',
                                                ),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          appState.deleteAdminContentReference(
                                            refItem.id,
                                          ),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: AppColors.error,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Text(
                              refItem.title,
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(AppStrings.of(context).tr('${refItem.authorOrSource} • ${refItem.publishedDate} • ${refItem.viewsCount} قراءة'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: subColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              refItem.summary,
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
