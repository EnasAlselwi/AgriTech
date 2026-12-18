import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 2: Farmer Management (`إدارة المزارعين`).
class AdminFarmersPage extends StatefulWidget {
  const AdminFarmersPage({super.key});

  @override
  State<AdminFarmersPage> createState() => _AdminFarmersPageState();
}

class _AdminFarmersPageState extends State<AdminFarmersPage> {
  String _selectedStatus = 'all'; // 'all' | 'active' | 'pending' | 'suspended'
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showFarmerDetailsSheet(
    BuildContext context,
    AdminFarmerModel farmer,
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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: Directionality.of(context),
          child: Padding(
            key: const Key('admin_farmer_details_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.outlineVariant,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          farmer.name,
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            farmer.email,
                            style: AppTextStyles.bodySm.copyWith(
                              color: subColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const Divider(height: 20),
                _FarmerRow(
                  label: AppStrings.of(context).tr('رقم المزارع:'),
                  value: '#${farmer.id}',
                  textColor: textColor,
                  subColor: subColor,
                  isLtr: true,
                ),
                const Divider(height: 14),
                _FarmerRow(
                  label: AppStrings.of(context).tr('رقم الهاتف:'),
                  value: farmer.phone,
                  textColor: textColor,
                  subColor: subColor,
                  isLtr: true,
                ),
                const Divider(height: 14),
                _FarmerRow(
                  label: AppStrings.of(context).tr('المحافظة والمديرية:'),
                  value: AppStrings.of(context).tr('محافظة ${farmer.governorate} - ${farmer.district}'),
                  textColor: textColor,
                  subColor: subColor,
                ),
                const Divider(height: 14),
                _FarmerRow(
                  label: AppStrings.of(context).tr('المزارع والأجهزة المربوطة:'),
                  value:
                      AppStrings.of(context).tr('${farmer.farmsCount} مزارع • ${farmer.connectedDevicesCount} أجهزة متصلة'),
                  textColor: textColor,
                  subColor: subColor,
                ),
                const Divider(height: 14),
                _FarmerRow(
                  label: AppStrings.of(context).tr('تاريخ التسجيل:'),
                  value: farmer.registrationDate,
                  textColor: textColor,
                  subColor: subColor,
                  isLtr: true,
                ),
                if (farmer.notes.isNotEmpty) ...[
                  const Divider(height: 14),
                  Text(
                    farmer.notes,
                    style: AppTextStyles.bodySm.copyWith(color: subColor),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (farmer.status != 'active')
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('admin_farmer_activate_btn'),
                          onPressed: () {
                            appState.updateAdminFarmerStatus(
                              farmer.id,
                              'active',
                            );
                            Navigator.of(sheetContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context).tr('تم تفعيل حساب المزارع ${farmer.name} بنجاح'),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.check, size: 16),
                          label: Text(AppStrings.of(context).tr('تفعيل الحساب')),
                        ),
                      ),
                    if (farmer.status != 'active' &&
                        farmer.status != 'suspended')
                      const SizedBox(width: 10),
                    if (farmer.status != 'suspended')
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('admin_farmer_suspend_btn'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                          ),
                          onPressed: () {
                            appState.updateAdminFarmerStatus(
                              farmer.id,
                              'suspended',
                            );
                            Navigator.of(sheetContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context).tr('تم إيقاف حساب المزارع ${farmer.name} مؤقتاً'),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.block, size: 16),
                          label: Text(AppStrings.of(context).tr('إيقاف الحساب مؤقتاً')),
                        ),
                      ),
                  ],
                ),
              ],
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
    final filtered = appState.adminFarmers.where((f) {
      if (_selectedStatus != 'all' && f.status != _selectedStatus) {
        return false;
      }
      if (query.isNotEmpty) {
        return f.name.toLowerCase().contains(query) ||
            f.email.toLowerCase().contains(query) ||
            f.governorate.toLowerCase().contains(query) ||
            f.district.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    final totalFarmers = appState.adminFarmers.length;
    final activeFarmers = appState.adminFarmers
        .where((f) => f.status == 'active')
        .length;
    final pendingFarmers = appState.adminFarmers
        .where((f) => f.status == 'pending')
        .length;
    final suspendedFarmers = appState.adminFarmers
        .where((f) => f.status == 'suspended')
        .length;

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
              title: AppStrings.of(context).tr('إدارة المزارعين'),
              subtitle: AppStrings.of(context).tr('متابعة حسابات المزارعين المسجلين ومزارعهم وحالة النشاط'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Summary Card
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
                            child: _MiniStatCol(
                              value: '$totalFarmers',
                              label: AppStrings.of(context).tr('إجمالي المزارعين'),
                              color: AppColors.primary,
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _MiniStatCol(
                              value: '$activeFarmers',
                              label: AppStrings.of(context).tr('نشط'),
                              color: const Color(0xFF059669),
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _MiniStatCol(
                              value: '$pendingFarmers',
                              label: AppStrings.of(context).tr('بانتظار التفعيل'),
                              color: const Color(0xFFD97706),
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _MiniStatCol(
                              value: '$suspendedFarmers',
                              label: AppStrings.of(context).tr('موقوف'),
                              color: AppColors.error,
                              subColor: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Search Bar
                  TextField(
                    key: const Key('admin_farmers_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.of(context).tr('ابحث باسم المزارع أو البريد أو المحافظة...'),
                      prefixIcon: Icon(Icons.search, size: 18),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in const [
                          ('all', 'الكل'),
                          ('active', 'نشط'),
                          ('pending', 'بانتظار التفعيل'),
                          ('suspended', 'موقوف'),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 6),
                            child: ChoiceChip(
                              label: Text(AppStrings.of(context).tr(item.$2)),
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
                    (farmer) => Padding(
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
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.person_outline,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    farmer.name,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      farmer.email,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(AppStrings.of(context).tr('محافظة ${farmer.governorate} • ${farmer.farmsCount} مزارع • ${farmer.connectedDevicesCount} أجهزة'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10.5,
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
                                    color: farmer.status == 'active'
                                        ? const Color(0xFFE8F6E8)
                                        : (farmer.status == 'pending'
                                              ? const Color(0xFFFFF4E5)
                                              : const Color(0xFFFEE2E2)),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    farmer.statusLabelAr,
                                    style: AppTextStyles.labelSm.copyWith(
                                      fontSize: 10,
                                      color: farmer.status == 'active'
                                          ? const Color(0xFF227113)
                                          : (farmer.status == 'pending'
                                                ? const Color(0xFFD97706)
                                                : AppColors.error),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  key: Key(
                                    'admin_farmer_details_btn_${farmer.id}',
                                  ),
                                  onTap: () =>
                                      _showFarmerDetailsSheet(context, farmer),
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
                                    child: Text(AppStrings.of(context).tr('عرض التفاصيل'),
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

class _MiniStatCol extends StatelessWidget {
  const _MiniStatCol({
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

class _FarmerRow extends StatelessWidget {
  const _FarmerRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.isLtr = false,
  });

  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(AppStrings.of(context).tr(label), style: AppTextStyles.bodySm.copyWith(color: subColor)),
        const SizedBox(width: 8),
        Flexible(
          child: isLtr
              ? Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    value,
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : Text(
                  value,
                  textAlign: TextAlign.end,
                  style: AppTextStyles.labelMd.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ],
    );
  }
}
