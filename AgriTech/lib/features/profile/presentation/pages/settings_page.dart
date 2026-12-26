import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../features/support/presentation/pages/support_ticket_details_page.dart';
import '../../../../routes/app_routes.dart';
import '../../../../services/database/app_database.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 14 (`agritech_1` — Settings / `الإعدادات`).
/// Reproduces `design_reference/stitch_agritech_mobile_auth_redesign/agritech_1/screen.png`
/// and `code.html`.
/// Supports full Arabic (RTL) and English (LTR) localization and restricts
/// scrolling strictly to the white content container.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark ? AppColors.onSurface : AppColors.surfaceContainerLow;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final headingColor = isDark ? AppColors.inversePrimary : AppColors.primary;

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            AgriTechInternalHeader(
              title: strings.settingsTitle,
              subtitle: strings.settingsSubtitle,
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Section Header: `تفضيلات التطبيق` / `Application Preferences`
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 16,
                        decoration: BoxDecoration(
                          color: headingColor,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.appPreferencesSection,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelLg.copyWith(
                            color: headingColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Language (`اللغة` / `Language`)
                  _SubSectionTitle(
                    icon: Icons.translate,
                    title: strings.languageTitle,
                    textColor: textColor,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _LanguageCard(
                          key: const Key('settings_lang_ar_button'),
                          title: strings.arabicLabel,
                          badgeText: strings.arabicBadge,
                          selected: appState.isArabic,
                          isDark: isDark,
                          textColor: textColor,
                          subColor: subColor,
                          onTap: () => appState.setLanguageCode('ar'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _LanguageCard(
                          key: const Key('settings_lang_en_button'),
                          title: strings.englishLabel,
                          badgeText: strings.englishBadge,
                          selected: !appState.isArabic,
                          isDark: isDark,
                          textColor: textColor,
                          subColor: subColor,
                          onTap: () => appState.setLanguageCode('en'),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(height: 1),
                  ),

                  // Appearance (`المظهر` / `Appearance`)
                  _SubSectionTitle(
                    icon: Icons.palette_outlined,
                    title: strings.appearanceTitle,
                    textColor: textColor,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ThemeOptionButton(
                            key: const Key('settings_theme_light'),
                            icon: Icons.light_mode_outlined,
                            label: strings.themeLight,
                            selected: appState.themeMode == ThemeMode.light,
                            isDark: isDark,
                            textColor: textColor,
                            subColor: subColor,
                            onTap: () => appState.setThemeMode(ThemeMode.light),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ThemeOptionButton(
                            key: const Key('settings_theme_dark'),
                            icon: Icons.dark_mode_outlined,
                            label: strings.themeDark,
                            selected: appState.themeMode == ThemeMode.dark,
                            isDark: isDark,
                            textColor: textColor,
                            subColor: subColor,
                            onTap: () => appState.setThemeMode(ThemeMode.dark),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ThemeOptionButton(
                            key: const Key('settings_theme_system'),
                            icon: Icons.settings_brightness_outlined,
                            label: strings.themeSystem,
                            selected: appState.themeMode == ThemeMode.system,
                            isDark: isDark,
                            textColor: textColor,
                            subColor: subColor,
                            onTap: () =>
                                appState.setThemeMode(ThemeMode.system),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(height: 1),
                  ),

                  // Notifications (`الإشعارات` / `Notifications`)
                  _SubSectionTitle(
                    icon: Icons.notifications_outlined,
                    title: strings.notificationsSectionTitle,
                    textColor: textColor,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.agriAlertsTitle,
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                strings.agriAlertsDescription,
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Switch(
                          value: appState.agriculturalNotifications,
                          thumbColor: const WidgetStatePropertyAll(
                            Colors.white,
                          ),
                          activeTrackColor: AppColors.primaryContainer,
                          onChanged: appState.setAgriculturalNotifications,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    key: const Key('settings_notification_history_tile'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showNotificationsSheet(context, appState),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.history_rounded,
                            color: headingColor,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              strings.isAr
                                  ? 'سجل الإشعارات'
                                  : 'Notification History',
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (appState.unreadNotificationCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${appState.unreadNotificationCount}',
                                style: AppTextStyles.labelSm.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: subColor,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(height: 1),
                  ),

                  // Connection & Sync (`الاتصال والمزامنة` / `Connection & Sync`)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _SubSectionTitle(
                          icon: Icons.cloud_sync_outlined,
                          title: strings.syncAndConnectionTitle,
                          textColor: textColor,
                          isDark: isDark,
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('settings_sync_button'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final result = await appState.triggerManualSyncAsync();
                          if (!context.mounted) return;
                          final String msg;
                          if (!result.backendReachable &&
                              appState.currentUser != null) {
                            msg = strings.isAr
                                ? 'الخادم غير متصل حالياً. بقيت العمليات المعلقة محفوظة.'
                                : 'Server unreachable. Pending operations remain safely queued.';
                          } else if (result.authPaused) {
                            msg = strings.isAr
                                ? 'تم إيقاف المزامنة مؤقتاً لانتهاء الجلسة. يرجى تسجيل الدخول مجدداً.'
                                : 'Sync paused due to expired session. Please sign in again.';
                          } else if (result.failedCount > 0 ||
                              result.conflictCount > 0) {
                            msg = strings.isAr
                                ? 'اكتملت المزامنة الجزئية: تمت مزامنة ${result.syncedCount}، وفشل ${result.failedCount}، وتعارض ${result.conflictCount}.'
                                : 'Partial sync: ${result.syncedCount} synced, ${result.failedCount} failed, ${result.conflictCount} conflicts.';
                          } else {
                            msg = strings.isAr
                                ? 'تمت المزامنة بنجاح (${result.syncedCount} عملية مرسلة).'
                                : 'Sync completed (${result.syncedCount} operations sent).';
                          }
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(msg),
                              duration: const Duration(seconds: 3),
                            ),
                          );
                        },
                        icon: Icon(Icons.sync, size: 16, color: headingColor),
                        label: Text(
                          strings.refreshAction,
                          style: AppTextStyles.labelSm.copyWith(
                            color: headingColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: InkWell(
                      onTap: () => appState.checkServerHealth(),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: appState.isServerReachable
                                      ? AppColors.primaryContainer
                                      : AppColors.error,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                strings.connectionStatusLabel,
                                style: AppTextStyles.bodyMd.copyWith(
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                appState.isServerReachable
                                    ? strings.connectedToServer
                                    : (appState.isArabic
                                          ? AppStrings.tr('غير متصل')
                                          : 'Offline'),
                                style: AppTextStyles.labelMd.copyWith(
                                  color: appState.isServerReachable
                                      ? headingColor
                                      : AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                appState.isServerReachable
                                    ? Icons.wifi
                                    : Icons.wifi_off,
                                size: 16,
                                color: appState.isServerReachable
                                    ? headingColor
                                    : AppColors.error,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('settings_sync_diagnostics_card'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _SyncMetricChip(
                              label: strings.isAr ? 'معلقة' : 'Pending',
                              value: '${appState.syncStatus.pendingCount}',
                              color: appState.syncStatus.pendingCount > 0
                                  ? const Color(0xFFB45309)
                                  : subColor,
                            ),
                            _SyncMetricChip(
                              label: strings.isAr ? 'ناجحة' : 'Synced',
                              value: '${appState.syncStatus.syncedCount}',
                              color: AppColors.primaryContainer,
                            ),
                            _SyncMetricChip(
                              label: strings.isAr ? 'فاشلة' : 'Failed',
                              value: '${appState.syncStatus.failedCount}',
                              color: appState.syncStatus.failedCount > 0
                                  ? AppColors.error
                                  : subColor,
                            ),
                          ],
                        ),
                        if (appState.syncStatus.lastSyncAtUtc != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            strings.isAr
                                ? 'آخر مزامنة: ${appState.syncStatus.lastSyncAtUtc!.toLocal().toIso8601String().substring(0, 19).replaceFirst('T', ' ')}'
                                : 'Last sync: ${appState.syncStatus.lastSyncAtUtc!.toLocal().toIso8601String().substring(0, 19).replaceFirst('T', ' ')}',
                            style: AppTextStyles.labelSm.copyWith(color: subColor),
                          ),
                        ],
                        if (appState.syncStatus.authPaused) ...[
                          const SizedBox(height: 4),
                          Text(
                            strings.isAr
                                ? 'المزامنة متوقفة مؤقتاً لحين تجديد الجلسة.'
                                : 'Sync paused until session is refreshed.',
                            style: AppTextStyles.labelSm.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        if ((appState.syncStatus.lastError ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            appState.syncStatus.lastError!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSm.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (appState.syncStatus.failedCount > 0)
                    FutureBuilder<List<SyncQueueItem>>(
                      future: appState.fetchPermanentFailedSyncItems(),
                      builder: (context, snapshot) {
                        final items = snapshot.data ?? const <SyncQueueItem>[];
                        if (items.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            key: const Key('settings_permanent_sync_errors'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.errorSoftBackground,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.isAr
                                      ? AppStrings.tr('عمليات متوقفة بسبب خطأ دائم (${items.length})')
                                      : 'Stopped operations with permanent errors (${items.length})',
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...items.map((item) {
                                  final err = (item.lastError ?? '').trim();
                                  final summary = err.length > 90
                                      ? '${err.substring(0, 90)}...'
                                      : (err.isEmpty
                                            ? (strings.isAr
                                                  ? AppStrings.tr('خطأ غير محدد')
                                                  : 'Unknown error')
                                            : err);
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${item.entityType}:${item.operation}',
                                                style: AppTextStyles.labelSm
                                                    .copyWith(
                                                      color: AppColors.error,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              Text(
                                                summary,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.bodySm
                                                    .copyWith(
                                                      color: subColor,
                                                      fontSize: 11,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (item.id != null)
                                          TextButton(
                                            key: Key(
                                              'dismiss_sync_error_${item.id}',
                                            ),
                                            onPressed: () async {
                                              final confirmed =
                                                  await showDialog<bool>(
                                                    context: context,
                                                    builder: (dialogCtx) =>
                                                        AlertDialog(
                                                          title: Text(
                                                            strings.isAr
                                                                ? AppStrings.tr('تجاهل العملية الفاشلة؟')
                                                                : 'Dismiss failed operation?',
                                                          ),
                                                          content: Text(
                                                            strings.isAr
                                                                ? AppStrings.tr('سيتم حذف هذه العملية المتوقفة فقط ولن تتأثر أي عمليات أخرى.')
                                                                : 'Only this permanently failed operation will be removed; other queued operations remain intact.',
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                    dialogCtx,
                                                                  ).pop(false),
                                                              child: Text(
                                                                strings.isAr
                                                                    ? AppStrings.tr('إلغاء')
                                                                    : 'Cancel',
                                                              ),
                                                            ),
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.of(
                                                                    dialogCtx,
                                                                  ).pop(true),
                                                              child: Text(
                                                                strings.isAr
                                                                    ? AppStrings.tr('حذف')
                                                                    : 'Remove',
                                                                style: const TextStyle(
                                                                  color: AppColors
                                                                      .error,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                  );
                                              if (confirmed == true) {
                                                await appState
                                                    .dismissPermanentFailedSyncItem(
                                                      item.id!,
                                                    );
                                              }
                                            },
                                            child: Text(
                                              strings.isAr
                                                  ? AppStrings.tr('تجاهل')
                                                  : 'Dismiss',
                                              style: AppTextStyles.labelSm
                                                  .copyWith(
                                                    color: AppColors.error,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.history, size: 18, color: subColor),
                            const SizedBox(width: 8),
                            Text(
                              strings.lastFieldSyncLabel,
                              style: AppTextStyles.bodyMd.copyWith(
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.inverseSurface
                                : AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            strings.syncTimeDisplay(appState.lastSyncText),
                            style: AppTextStyles.labelSm.copyWith(
                              color: subColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(height: 1),
                  ),

                  // Help & Support (`المساعدة والدعم` / `Help & Support`)
                  _SubSectionTitle(
                    icon: Icons.help_outline,
                    title: strings.helpAndSupportTitle,
                    textColor: textColor,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),
                  _InteractiveSupportTile(
                    key: const Key('settings_user_guide_button'),
                    icon: Icons.menu_book_outlined,
                    title: strings.userGuideTitle,
                    subtitle: strings.userGuideSubtitle,
                    cardBg: cardBg,
                    textColor: textColor,
                    subColor: subColor,
                    isDark: isDark,
                    onTap: () => showAgriTechUserGuideSheet(context),
                  ),
                  const SizedBox(height: 10),
                  _InteractiveSupportTile(
                    key: const Key('settings_support_team_button'),
                    icon: Icons.support_agent_outlined,
                    title: strings.supportTeamTitle,
                    subtitle: strings.supportTeamSubtitle,
                    cardBg: cardBg,
                    textColor: textColor,
                    subColor: subColor,
                    isDark: isDark,
                    onTap: () => showAgriTechSupportSheet(context),
                  ),
                  if (appState.isAuthenticated) ...[
                    const SizedBox(height: 10),
                    _InteractiveSupportTile(
                      key: const Key('settings_my_support_tickets_button'),
                      icon: Icons.confirmation_number_outlined,
                      title: strings.supportMyTicketsTitle,
                      subtitle: strings.supportMyTicketsSubtitle,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      isDark: isDark,
                      onTap: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.mySupportTickets),
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Divider(height: 1),
                  ),

                  // About the Application (`حول التطبيق` / `About the Application`)
                  _SubSectionTitle(
                    icon: Icons.info_outline,
                    title: strings.aboutAppTitle,
                    textColor: textColor,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(16),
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
                                    width: 38,
                                    height: 38,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.inverseSurface
                                          : AppColors.surfaceContainerLowest,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Image.asset(
                                      'lib/assets/logos/agritech_logo.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'AgriTech',
                                          style: AppTextStyles.headlineSm.copyWith(
                                            color: textColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          strings.appTagline,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: headingColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.inverseSurface
                                    : AppColors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'v${AppState.appVersionLabel}',
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          strings.aboutAppDescription,
                          style: AppTextStyles.bodySm.copyWith(
                            color: subColor,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            InkWell(
                              key: const Key('settings_privacy_policy_button'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => showAgriTechPrivacyModal(context),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      strings.privacyPolicyTitle,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.open_in_new,
                                      size: 14,
                                      color: subColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            InkWell(
                              key: const Key('settings_terms_of_use_button'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => showAgriTechTermsModal(context),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      strings.termsOfUseTitle,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.open_in_new,
                                      size: 14,
                                      color: subColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Sign Out Button (`تسجيل الخروج` / `Sign Out`)
                  ElevatedButton.icon(
                    key: const Key('settings_logout_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.errorSoftBackground,
                      foregroundColor: AppColors.error,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => showAgriTechLogoutDialog(context),
                    icon: const Icon(Icons.logout, size: 20),
                    label: Text(
                      strings.logoutTitle,
                      style: AppTextStyles.labelLg.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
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

class _SubSectionTitle extends StatelessWidget {
  const _SubSectionTitle({
    required this.icon,
    required this.title,
    required this.textColor,
    required this.isDark,
  });

  final IconData icon;
  final String title;
  final Color textColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isDark ? AppColors.onSurface : AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppColors.primaryContainer),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.headlineSm.copyWith(
              color: textColor,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    super.key,
    required this.title,
    required this.badgeText,
    required this.selected,
    required this.isDark,
    required this.textColor,
    required this.subColor,
    required this.onTap,
  });

  final String title;
  final String badgeText;
  final bool selected;
  final bool isDark;
  final Color textColor;
  final Color subColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppColors.onSurface : AppColors.surfaceContainerLow)
              : (isDark
                    ? AppColors.onSurface.withValues(alpha: 0.5)
                    : AppColors.surfaceContainerHighest.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppColors.primaryContainer.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelLg.copyWith(
                        color: selected
                            ? (isDark
                                  ? AppColors.inversePrimary
                                  : AppColors.primary)
                            : subColor,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryFixed,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSm.copyWith(
                            fontSize: 10,
                            color: AppColors.onPrimaryFixed,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: selected
                  ? (isDark ? AppColors.inversePrimary : AppColors.primary)
                  : AppColors.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOptionButton extends StatelessWidget {
  const _ThemeOptionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.isDark,
    required this.textColor,
    required this.subColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool isDark;
  final Color textColor;
  final Color subColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final activeColor = isDark ? AppColors.inversePrimary : AppColors.primary;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: selected ? activeColor : subColor),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.labelMd.copyWith(
                color: selected ? activeColor : subColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveSupportTile extends StatelessWidget {
  const _InteractiveSupportTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.cardBg,
    required this.textColor,
    required this.subColor,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color cardBg;
  final Color textColor;
  final Color subColor;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.inverseSurface
                    : AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primaryContainer, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.labelLg.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodySm.copyWith(color: subColor),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: subColor, size: 20),
          ],
        ),
      ),
    );
  }
}

void _showNotificationsSheet(BuildContext context, AppState appState) {
  appState.refreshNotifications();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return AnimatedBuilder(
        animation: appState,
        builder: (ctx, _) {
          final isAr = appState.isArabic;
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final items = appState.notifications;
          return Directionality(
            textDirection: appState.textDirection,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.72,
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.onSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isAr ? 'سجل الإشعارات' : 'Notification History',
                          style: AppTextStyles.headlineSm.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.inverseOnSurface
                                : AppColors.onSurface,
                          ),
                        ),
                      ),
                      if (appState.unreadNotificationCount > 0)
                        TextButton(
                          onPressed: () async {
                            try {
                              await appState.markAllNotificationsRead();
                            } catch (_) {}
                          },
                          child: Text(
                            isAr ? 'تحديد الكل كمقروء' : 'Mark all read',
                            style: AppTextStyles.labelSm.copyWith(
                              color: AppColors.primaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        isAr
                            ? 'لا توجد إشعارات حتى الآن.'
                            : 'No notifications yet.',
                        style: AppTextStyles.bodyMd.copyWith(
                          color: isDark
                              ? AppColors.outlineVariant
                              : AppColors.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (itemCtx, idx) {
                          final n = items[idx];
                          final id = (n['notification_id'] as num?)?.toInt() ??
                              int.tryParse('${n['notification_id'] ?? ''}');
                          final isUnread = n['read_status'] == 'unread';
                          final title = (n['title'] ?? 'AgriTech').toString();
                          final message = (n['message'] ?? '').toString();
                          final type = (n['notification_type'] ?? '').toString();
                          final refId = (n['reference_id'] as num?)?.toInt() ??
                              int.tryParse('${n['reference_id'] ?? ''}');
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            leading: Icon(
                              isUnread
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_none_rounded,
                              color: isUnread
                                  ? AppColors.primaryContainer
                                  : AppColors.onSurfaceVariant,
                            ),
                            title: Text(
                              title,
                              style: AppTextStyles.labelLg.copyWith(
                                fontWeight: isUnread
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isDark
                                    ? AppColors.inverseOnSurface
                                    : AppColors.onSurface,
                              ),
                            ),
                            subtitle: message.isNotEmpty
                                ? Text(
                                    message,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: isDark
                                          ? AppColors.outlineVariant
                                          : AppColors.onSurfaceVariant,
                                    ),
                                  )
                                : null,
                            onTap: () async {
                              if (id != null && isUnread) {
                                try {
                                  await appState.markNotificationRead(id);
                                } catch (_) {}
                              }
                              if (!sheetCtx.mounted) return;
                              Navigator.of(sheetCtx).pop();
                              _navigateFromInAppNotification(
                                context,
                                appState,
                                type,
                                refId,
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

void _navigateFromInAppNotification(
  BuildContext context,
  AppState appState,
  String notificationType,
  int? referenceId,
) {
  final nav = Navigator.of(context);
  switch (notificationType) {
    case 'inquiry':
      if (referenceId != null && referenceId > 0) {
        nav.pushNamed(
          AppRoutes.supportTicketDetails,
          arguments: SupportTicketDetailsArgs(
            ticketId: referenceId,
            isAdmin: appState.isAdmin,
          ),
        );
        return;
      }
      nav.pushNamed(
        appState.isAdmin
            ? AppRoutes.adminSupportTickets
            : AppRoutes.mySupportTickets,
      );
    case 'sensor_alert':
      if (appState.isFarmer && referenceId != null && referenceId > 0) {
        nav.pushNamed(AppRoutes.iotSensorDetails, arguments: referenceId);
        return;
      }
      nav.pushNamed(
        appState.isFarmer
            ? AppRoutes.monitoring
            : AppRoutes.homeRouteForRole(appState.activeRole),
      );
    case 'disease_alert':
      nav.pushNamed(
        appState.isFarmer
            ? AppRoutes.diagnosisHistory
            : AppRoutes.homeRouteForRole(appState.activeRole),
      );
    case 'reservation_order':
      nav.pushNamed(
        appState.isBuyer
            ? AppRoutes.buyerHome
            : (appState.isFarmer
                  ? AppRoutes.myProducts
                  : AppRoutes.adminDashboard),
      );
    case 'system':
      if (referenceId != null && referenceId > 0) {
        nav.pushNamed(
          appState.isAdmin
              ? AppRoutes.adminProducts
              : (appState.isFarmer
                    ? AppRoutes.myProducts
                    : AppRoutes.homeRouteForRole(appState.activeRole)),
        );
      }
    default:
      break;
  }
}

class _SyncMetricChip extends StatelessWidget {
  const _SyncMetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label: $value',
          style: AppTextStyles.labelSm.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
