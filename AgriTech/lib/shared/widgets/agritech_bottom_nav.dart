import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../routes/app_routes.dart';

/// Enum representing the 5 tabs in the authenticated bottom navigation bar.
enum AgriTechNavTab { home, monitoring, diagnosis, farms, account }

/// The 5-tab bottom navigation bar matching the Stitch internal screen designs.
/// Appears ONLY on authenticated internal screens (never on Login, Register,
/// Forgot Password, Settings, or General Settings).
///
/// The green circular active indicator (`AppColors.tertiary`) slides smoothly
/// to whichever tab is currently selected across all 5 tabs in both RTL and LTR.
class AgriTechBottomNav extends StatelessWidget {
  const AgriTechBottomNav({super.key, required this.currentTab});

  final AgriTechNavTab currentTab;

  void _onTapTab(BuildContext context, AgriTechNavTab tab) {
    if (tab == currentTab) return;
    final String targetRoute;
    switch (tab) {
      case AgriTechNavTab.home:
        targetRoute = AppRoutes.home;
      case AgriTechNavTab.monitoring:
        targetRoute = AppRoutes.monitoring;
      case AgriTechNavTab.diagnosis:
        targetRoute = AppRoutes.diagnosis;
      case AgriTechNavTab.farms:
        targetRoute = AppRoutes.myFarms;
      case AgriTechNavTab.account:
        targetRoute = AppRoutes.myAccount;
    }
    // Switching between top-level farmer sections keeps the navigation stack
    // flat so main sections always display Settings instead of Back.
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

    const tabs = <AgriTechNavTab>[
      AgriTechNavTab.home,
      AgriTechNavTab.monitoring,
      AgriTechNavTab.diagnosis,
      AgriTechNavTab.farms,
      AgriTechNavTab.account,
    ];
    final items = <(AgriTechNavTab, IconData, String, Key)>[
      (
        AgriTechNavTab.home,
        Icons.yard_outlined,
        strings.navHome,
        const Key('nav_tab_home'),
      ),
      (
        AgriTechNavTab.monitoring,
        Icons.sensors,
        strings.navMonitoring,
        const Key('nav_tab_monitoring'),
      ),
      (
        AgriTechNavTab.diagnosis,
        Icons.photo_camera_outlined,
        strings.navDiagnosis,
        const Key('nav_tab_diagnosis'),
      ),
      (
        AgriTechNavTab.farms,
        Icons.terrain_outlined,
        strings.navMyFarms,
        const Key('nav_tab_farms'),
      ),
      (
        AgriTechNavTab.account,
        Icons.manage_accounts_outlined,
        strings.navMyAccount,
        const Key('nav_tab_account'),
      ),
    ];
    final selectedIndex = tabs.indexOf(currentTab).clamp(0, tabs.length - 1);
    const circleSize = 40.0;
    const barHeight = 72.0;

    return Container(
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
                    key: const Key('bottom_nav_active_indicator'),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    start: indicatorStart,
                    top: 6,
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
                        _NavTabItem(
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
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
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
    final activeTextColor = isDark
        ? AppColors.inversePrimary
        : AppColors.primary;
    final inactiveColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    icon,
                    key: ValueKey('${icon.codePoint}_$isSelected'),
                    size: 21,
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
              style: AppTextStyles.labelSm.copyWith(
                fontSize: 11.2,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? activeTextColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
