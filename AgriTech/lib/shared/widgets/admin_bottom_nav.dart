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
    Navigator.of(context).pushNamed(targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainer;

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
            height: 74,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // 1. الرئيسية (Rightmost in RTL)
                _AdminNavItem(
                  key: const Key('admin_nav_tab_home'),
                  icon: Icons.dashboard_outlined,
                  label: strings.navHome,
                  isSelected: currentTab == AdminNavTab.home,
                  onTap: () => _onTapTab(context, AdminNavTab.home),
                ),
                // 2. المنتجات
                _AdminNavItem(
                  key: const Key('admin_nav_tab_products'),
                  icon: Icons.view_in_ar_outlined,
                  label: strings.navProducts,
                  isSelected: currentTab == AdminNavTab.products,
                  onTap: () => _onTapTab(context, AdminNavTab.products),
                ),
                // 3. التقارير (Center item)
                _AdminNavItem(
                  key: const Key('admin_nav_tab_reports'),
                  icon: Icons.bar_chart_rounded,
                  label: strings.navReports,
                  isSelected: currentTab == AdminNavTab.reports,
                  isCenterItem: true,
                  onTap: () => _onTapTab(context, AdminNavTab.reports),
                ),
                // 4. الأجهزة
                _AdminNavItem(
                  key: const Key('admin_nav_tab_devices'),
                  icon: Icons.memory_outlined,
                  label: strings.navDevices,
                  isSelected: currentTab == AdminNavTab.devices,
                  onTap: () => _onTapTab(context, AdminNavTab.devices),
                ),
                // 5. حسابي (Leftmost in RTL)
                _AdminNavItem(
                  key: const Key('admin_nav_tab_account'),
                  icon: Icons.manage_accounts_outlined,
                  label: strings.navMyAccount,
                  isSelected: currentTab == AdminNavTab.account,
                  onTap: () => _onTapTab(context, AdminNavTab.account),
                ),
              ],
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
    this.isCenterItem = false,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isCenterItem;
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isSelected)
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.tertiary,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              )
            else
              SizedBox(
                height: 28,
                child: Icon(icon, size: 22, color: inactiveColor),
              ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSm.copyWith(
                fontSize: 11,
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
