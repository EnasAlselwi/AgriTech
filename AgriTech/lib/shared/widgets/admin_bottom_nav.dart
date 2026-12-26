import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../routes/app_routes.dart';

/// Enum representing the 5 tabs in the Admin bottom navigation bar in RTL order:
/// 1. `الرئيسية` (home)
/// 2. `المنتجات` (products)
/// 3. `التقارير` (reports)
/// 4. `الأجهزة` (devices)
/// 5. `حسابي` (account)
enum AdminNavTab { home, products, reports, devices, account }

/// Unified 5-tab Admin bottom navigation bar matching the approved Admin
/// navigation reference (`media_1795864631913_0feae4ae.jpg`).
/// Used consistently across all Admin screens.
class AdminBottomNavigation extends StatelessWidget {
  const AdminBottomNavigation({super.key, required this.currentTab});

  final AdminNavTab currentTab;

  void _onTapTab(BuildContext context, AdminNavTab tab) {
    final String targetRoute;
    switch (tab) {
      case AdminNavTab.home:
        targetRoute = AppRoutes.adminDashboard;
      case AdminNavTab.products:
        targetRoute = AppRoutes.adminProducts;
      case AdminNavTab.reports:
        targetRoute = AppRoutes.adminReports;
      case AdminNavTab.devices:
        targetRoute = AppRoutes.adminDevices;
      case AdminNavTab.account:
        targetRoute = AppRoutes.adminAccount;
    }

    final currentRoute = ModalRoute.of(context)?.settings.name;
    if (tab == currentTab && currentRoute == targetRoute) {
      return;
    }
    // Keep the top-level Admin navigation stack flat so main sections never
    // accumulate duplicate routes and always display Settings instead of Back.
    Navigator.of(context).pushNamedAndRemoveUntil(
      targetRoute,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainer;

    const tabs = <AdminNavTab>[
      AdminNavTab.home,
      AdminNavTab.products,
      AdminNavTab.reports,
      AdminNavTab.devices,
      AdminNavTab.account,
    ];
    final items = <(AdminNavTab, IconData, String, Key)>[
      (
        AdminNavTab.home,
        Icons.dashboard_outlined,
        strings.navHome,
        const Key('admin_nav_tab_home'),
      ),
      (
        AdminNavTab.products,
        Icons.view_in_ar_outlined,
        strings.navProducts,
        const Key('admin_nav_tab_products'),
      ),
      (
        AdminNavTab.reports,
        Icons.bar_chart_rounded,
        strings.navReports,
        const Key('admin_nav_tab_reports'),
      ),
      (
        AdminNavTab.devices,
        Icons.memory_outlined,
        strings.navDevices,
        const Key('admin_nav_tab_devices'),
      ),
      (
        AdminNavTab.account,
        Icons.manage_accounts_outlined,
        strings.navMyAccount,
        const Key('admin_nav_tab_account'),
      ),
    ];
    final selectedIndex = tabs.indexOf(currentTab).clamp(0, tabs.length - 1);
    const circleSize = 38.0;
    const barHeight = 74.0;

    return Directionality(
      textDirection: strings.textDirection,
      child: Container(
        key: const Key('admin_bottom_nav'),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(
              color: isDark
                  ? AppColors.onSurfaceVariant
                  : AppColors.borderOutline,
              width: 1,
            ),
          ),
          boxShadow: const [
            BoxShadow(
              color: AppColors.ambientShadow,
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: barHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / tabs.length;
                final indicatorStart =
                    slotWidth * selectedIndex + (slotWidth - circleSize) / 2;
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      key: const Key('admin_bottom_nav_active_indicator'),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      start: indicatorStart,
                      top: 8,
                      child: Container(
                        width: circleSize,
                        height: circleSize,
                        decoration: const BoxDecoration(
                          color: AppColors.tertiary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x331E4E12),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final item in items)
                          _AdminNavItem(
                            key: item.$4,
                            icon: item.$2,
                            label: item.$3,
                            isSelected: currentTab == item.$1,
                            onTap: () => _onTapTab(context, item.$1),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.inversePrimary : AppColors.primary;
    final inactiveColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final textColor = isSelected ? activeColor : inactiveColor;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            SizedBox(
              width: 38,
              height: 38,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    icon,
                    key: ValueKey('${icon.codePoint}_$isSelected'),
                    size: 20,
                    color: isSelected ? Colors.white : inactiveColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.labelSm.copyWith(
                fontSize: 10.5,
                height: 1.1,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
