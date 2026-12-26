import '../../../../services/storage/csv_export_helper.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 6: Sensor Details and Readings (`تفاصيل الحساس`) — Faithful implementation of `agritech_9`.
/// Evaluates the current sensor reading against its configured agricultural
/// thresholds (`minThreshold` / `maxThreshold`) and displays normal status or
/// out-of-range warnings and recommended actions.
class SensorDetailsPage extends StatefulWidget {
  const SensorDetailsPage({super.key});

  @override
  State<SensorDetailsPage> createState() => _SensorDetailsPageState();
}

class _SensorDetailsPageState extends State<SensorDetailsPage> {
  int _selectedRangeIndex = 0; // 0: 24 ساعة, 1: 7 أيام, 2: 30 يومًا
  String? _loadedSensorId;
  int _loadedRangeIndex = -1;
  List<SensorChartPointModel> _chartPoints = const [];
  List<SensorReadingLogEntry>? _historyLogs;
  bool _isLoadingHistory = false;

  String get _rangeCode => switch (_selectedRangeIndex) {
    1 => '7d',
    2 => '30d',
    _ => '24h',
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    if (appState.sensors.isEmpty) return;
    final idx = appState.selectedSensorIndex.clamp(0, appState.sensors.length - 1);
    final sensor = appState.sensors[idx];
    if (_loadedSensorId != sensor.id || _loadedRangeIndex != _selectedRangeIndex) {
      _loadSensorData(appState, sensor);
    }
  }

  Future<void> _loadSensorData(AppState appState, SensorItemModel sensor) async {
    _loadedSensorId = sensor.id;
    _loadedRangeIndex = _selectedRangeIndex;
    setState(() => _isLoadingHistory = true);
    final data = await appState.fetchSensorDetailsData(sensor, range: _rangeCode);
    if (!mounted) return;
    setState(() {
      _chartPoints = data.points;
      _historyLogs = data.history;
      _isLoadingHistory = false;
    });
  }

  Future<void> _exportCsv(
    BuildContext context,
    SensorItemModel sensor,
    List<SensorReadingLogEntry> logs,
  ) async {
    try {
      final appState = AppStateScope.of(context);
      final numericId = int.tryParse(sensor.id.split('_').first);
      String csvText;
      if (appState.currentUser != null && numericId != null) {
        try {
          csvText = await appState.exportReadingsCsv(sensorId: numericId);
        } catch (_) {
          final buf = StringBuffer('value,unit,timestamp,status\n');
          for (final row in logs) {
            final ts = row.timeText.replaceAll(',', ' ');
            final st = row.statusLabel.replaceAll(',', ' ');
            buf.writeln('${row.value},${row.unit},$ts,$st');
          }
          csvText = buf.toString();
        }
      } else {
        final buf = StringBuffer('value,unit,timestamp,status\n');
        for (final row in logs) {
          final ts = row.timeText.replaceAll(',', ' ');
          final st = row.statusLabel.replaceAll(',', ' ');
          buf.writeln('${row.value},${row.unit},$ts,$st');
        }
        csvText = buf.toString();
      }
      final safeId = sensor.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final savedPath = await saveCsvToUserDownloads(
        fileName: 'agritech_${safeId}_${DateTime.now().millisecondsSinceEpoch}.csv',
        csvContent: csvText,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            AppStrings.tr('تم حفظ ملف CSV في مجلد التنزيلات:\n$savedPath'),
            style: AppTextStyles.bodySm.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.inverseSurface,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.tr('تعذر تصدير ملف CSV حالياً.'))),
      );
    }
  }

  IconData _iconForSensor(String iconType) {
    switch (iconType) {
      case 'temp':
        return Icons.device_thermostat;
      case 'humidity':
        return Icons.water_damage_outlined;
      case 'soil':
        return Icons.water_drop_outlined;
      default:
        return Icons.tune;
    }
  }

  void _showSensorSelectorSheet(BuildContext context, AppState appState) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.tr('اختر الحساس لعرض تفاصيله'),
                  style: AppTextStyles.headlineSm.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ...List.generate(appState.sensors.length, (idx) {
                  final s = appState.sensors[idx];
                  final isSelected = idx == appState.selectedSensorIndex;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primaryContainer
                              : AppColors.borderOutline,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      tileColor: isSelected
                          ? AppColors.badgeSoftGreen.withValues(
                              alpha: isDark ? 0.15 : 0.6,
                            )
                          : null,
                      leading: Icon(
                        _iconForSensor(s.iconType),
                        color: AppColors.primaryContainer,
                      ),
                      title: Text(
                        AppStrings.tr(s.shortName),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${AppStrings.tr(s.measurementType)} • ${s.currentValue} ${s.unit}',
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check,
                              color: AppColors.primaryContainer,
                            )
                          : null,
                      onTap: () {
                        appState.selectSensor(idx);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                  );
                }),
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
    if (appState.sensors.isEmpty) {
      return Directionality(
        textDirection: AppStrings.of(context).textDirection,
        child: Scaffold(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? AppColors.onSurface
              : AppColors.authBannerBackground,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgriTechInternalHeader(
                title: AppStrings.tr('تفاصيل الحساس'),
                subtitle: AppStrings.tr('لا توجد قراءات مسجلة'),
                showBackButton: true,
              ),
              AgriTechWhiteSheetContainer(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    AppStrings.tr('لا توجد قراءات حساسات متاحة بعد لهذه المزرعة.'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final sensorIndex = appState.selectedSensorIndex.clamp(0, appState.sensors.length - 1);
    final sensor = appState.sensors[sensorIndex];
    final eval = sensor.evaluateReading();
    final sensorIcon = _iconForSensor(sensor.iconType);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final cardBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLowest;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    final isWarningOrAlert = eval.isOutOfRange || eval.isDisconnected;
    final statusBadgeBg = eval.isNormal
        ? AppColors.badgeSoftGreen
        : (eval.isDisconnected
              ? AppColors.errorContainer
              : const Color(0xFFFEF3C7));
    final statusBadgeFg = eval.isNormal
        ? AppColors.primaryContainer
        : (eval.isDisconnected ? AppColors.error : const Color(0xFFB45309));
    final statusIcon = eval.isNormal
        ? Icons.check_circle_outline
        : (eval.isDisconnected
              ? Icons.signal_wifi_off_outlined
              : (eval.state == 'low'
                    ? Icons.trending_down
                    : Icons.trending_up));

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('تفاصيل الحساس'),
              subtitle: AppStrings.tr('متابعة القراءات وتغيرها بمرور الوقت'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. الحساس المحدد ---
                  Text(
                    AppStrings.tr('الحساس المحدد'),
                    style: AppTextStyles.labelSm.copyWith(color: subColor),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    key: const Key('sensor_details_selector'),
                    onTap: () => _showSensorSelectorSheet(context, appState),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.onSurface
                            : AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFFB3F496),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              sensorIcon,
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        sensor.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.labelMd.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sensor.isOnline
                                            ? const Color(0xFFB3F496)
                                            : AppColors.errorContainer,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        sensor.isOnline ? AppStrings.tr('نشط') : AppStrings.tr('غير متصل'),
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: sensor.isOnline
                                              ? AppColors.onPrimaryFixed
                                              : AppColors.error,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${AppStrings.tr(sensor.measurementType)} • ${AppStrings.tr(sensor.updateInterval)}',
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.expand_more, color: subColor),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // --- 2. نوع القياس ومعدل التحديث ---
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : AppColors.badgeSoftGreen,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.badgeBorderGreen.withValues(
                          alpha: isDark ? 0.2 : 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: sensor.isOnline
                                ? AppColors.primaryContainer
                                : AppColors.error,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            sensorIcon,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.tr('نوع القياس'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                              Text(
                                AppStrings.tr(sensor.measurementType),
                                style: AppTextStyles.labelMd.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AppStrings.tr('معدل التحديث'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: subColor,
                              ),
                            ),
                            Text(
                              AppStrings.tr(sensor.updateInterval),
                              style: AppTextStyles.labelMd.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 3. معلومات الحساس ---
                  Container(
                    padding: const EdgeInsets.all(16),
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
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.sensors,
                                  size: 18,
                                  color: AppColors.primaryContainer,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppStrings.tr('معلومات الحساس'),
                                    style: AppTextStyles.labelLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: sensor.isOnline
                                    ? const Color(0xFFB3F496)
                                    : AppColors.errorContainer,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                sensor.isOnline ? AppStrings.tr('حساس متصل') : AppStrings.tr('غير متصل'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: sensor.isOnline
                                      ? AppColors.onPrimaryFixed
                                      : AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppStrings.tr('اسم الحساس والمعرف المكاني'),
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sensor.name,
                          style: AppTextStyles.labelMd.copyWith(
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.tr('المزرعة التابعة'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      sensor.farmName,
                                      style: AppTextStyles.labelMd.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                    Text(
                                      sensor.farmRegion,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.tr('حالة الاتصال'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: sensor.isOnline
                                                ? AppColors.primaryContainer
                                                : AppColors.error,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            AppStrings.tr(sensor.statusText),
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.labelMd
                                                .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: textColor,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      AppStrings.tr('آخر تحديث: ${sensor.lastUpdated}'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.inverseSurface
                                : AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.fingerprint,
                                    size: 16,
                                    color: subColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppStrings.tr('المعرف: ${sensor.id}'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.wifi_tethering,
                                    size: 16,
                                    color: subColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      AppStrings.tr('بروتوكول: ${sensor.protocol}'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 4. القراءة الحالية (With Threshold & Agricultural Rule Evaluation) ---
                  Container(
                    key: const Key('sensor_current_reading_card'),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isWarningOrAlert
                            ? const Color(0xFFF59E0B)
                            : borderColor,
                        width: isWarningOrAlert ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: statusBadgeBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    sensorIcon,
                                    color: statusBadgeFg,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppStrings.tr('القراءة الحالية'),
                                  style: AppTextStyles.labelLg.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                AppStrings.tr(sensor.unit),
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                sensor.currentValue,
                                style: AppTextStyles.headlineLg.copyWith(
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                  color: eval.isNormal
                                      ? (isDark
                                            ? AppColors.inversePrimary
                                            : AppColors.primary)
                                      : statusBadgeFg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: statusBadgeBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  statusIcon,
                                  size: 16,
                                  color: statusBadgeFg,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    eval.badgeText,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: statusBadgeFg,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.schedule, size: 14, color: subColor),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                AppStrings.tr('وقت القراءة: ${sensor.lastUpdated}'),
                                textAlign: TextAlign.center,
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Out-of-Range Warning & Agricultural Recommendation Box
                        // inside Current Reading section
                        if (isWarningOrAlert) ...[
                          const SizedBox(height: 14),
                          Container(
                            key: const Key(
                              'sensor_current_reading_recommendation_box',
                            ),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: eval.isDisconnected
                                  ? AppColors.errorSoftBackground
                                  : const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: eval.isDisconnected
                                    ? AppColors.error.withValues(alpha: 0.35)
                                    : const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      size: 18,
                                      color: statusBadgeFg,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        eval.recommendationTitle,
                                        style: AppTextStyles.labelMd.copyWith(
                                          color: statusBadgeFg,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppStrings.tr('حالة المؤشر: ${eval.directionLabel}'),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: statusBadgeFg,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppStrings.tr(eval.diagnosisText),
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: AppColors.onSurface,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.task_alt,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          AppStrings.tr('الإجراء الموصى به: ${eval.recommendedAction}'),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 5. مخطط تغير القراءات ---
                  Container(
                    padding: const EdgeInsets.all(16),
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
                          runSpacing: 8,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr('مخطط تغير القراءات'),
                                  style: AppTextStyles.labelLg.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  _isLoadingHistory
                                      ? AppStrings.tr('جاري تحميل البيانات التاريخية...')
                                      : AppStrings.tr('بيانات تاريخية حية (${_chartPoints.length} نقطة)'),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: subColor,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                            // Range Tabs
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.inverseSurface
                                    : AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _RangeTabChip(
                                      label: AppStrings.tr('24 ساعة'),
                                      selected: _selectedRangeIndex == 0,
                                      onTap: () {
                                        setState(() => _selectedRangeIndex = 0);
                                        _loadSensorData(appState, sensor);
                                      },
                                    ),
                                    _RangeTabChip(
                                      label: AppStrings.tr('7 أيام'),
                                      selected: _selectedRangeIndex == 1,
                                      onTap: () {
                                        setState(() => _selectedRangeIndex = 1);
                                        _loadSensorData(appState, sensor);
                                      },
                                    ),
                                    _RangeTabChip(
                                      label: AppStrings.tr('30 يومًا'),
                                      selected: _selectedRangeIndex == 2,
                                      onTap: () {
                                        setState(() => _selectedRangeIndex = 2);
                                        _loadSensorData(appState, sensor);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.onSurface,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${sensor.currentValue}${sensor.unit} • ${AppStrings.tr(sensor.lastUpdated)}',
                              style: AppTextStyles.labelSm.copyWith(
                                color: Colors.white,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 150,
                          child: CustomPaint(
                            painter: _SensorAreaChartPainter(
                              pointsData: _chartPoints,
                              fallbackValue:
                                  double.tryParse(sensor.currentValue) ?? 0.0,
                              isAlert: isWarningOrAlert,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children:
                                (_chartPoints.length >= 2
                                        ? _chartAxisLabels(_chartPoints)
                                        : [sensor.lastUpdated])
                                    .map(
                                      (t) => Text(
                                        AppStrings.tr(t),
                                        style: AppTextStyles.labelSm.copyWith(
                                          fontSize: 10,
                                          color: subColor,
                                        ),
                                      ),
                                    )
                                    .toList(),
                          ),
                        ),
                        const Divider(height: 20),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              AppStrings.tr(sensor.optimalRangeLabel),
                              style: AppTextStyles.labelSm.copyWith(
                                color: subColor,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isWarningOrAlert
                                      ? Icons.warning_amber_rounded
                                      : Icons.trending_up,
                                  size: 15,
                                  color: statusBadgeFg,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    AppStrings.tr(eval.chartFooterStatus),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: statusBadgeFg,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 6. سجل القراءات ---
                  Container(
                    padding: const EdgeInsets.all(16),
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
                            Icon(Icons.history, size: 18, color: subColor),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppStrings.tr('سجل القراءات'),
                                    style: AppTextStyles.labelLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    AppStrings.tr('أحدث ${(_historyLogs ?? sensor.recentReadings).length} قراءات مسجلة مرتبة من الأحدث إلى الأقدم'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (
                          var i = 0;
                          i < (_historyLogs ?? sensor.recentReadings).length &&
                              i < 10;
                          i++
                        ) ...[
                          _ReadingLogTile(
                            badgeValue: (_historyLogs ?? sensor.recentReadings)[i].value,
                            readingText:
                                '${(_historyLogs ?? sensor.recentReadings)[i].value} ${(_historyLogs ?? sensor.recentReadings)[i].unit}',
                            timeText: AppStrings.tr(
                              (_historyLogs ?? sensor.recentReadings)[i].timeText,
                            ),
                            statusLabel: AppStrings.tr(
                              (_historyLogs ?? sensor.recentReadings)[i].statusLabel,
                            ),
                            isWarning: (_historyLogs ?? sensor.recentReadings)[i].isWarning,
                          ),
                          if (i < (_historyLogs ?? sensor.recentReadings).length - 1 &&
                              i < 9)
                            SizedBox(height: 8),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => _exportCsv(
                            context,
                            sensor,
                            _historyLogs ?? sensor.recentReadings,
                          ),
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: Text(AppStrings.tr('تصدير السجل الكامل (CSV)')),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 7. توصية زراعية لحظية ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : const Color(0xFFFFF8EE),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFFED6A7)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFED6A7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isWarningOrAlert
                                ? Icons.warning_amber_rounded
                                : Icons.lightbulb_outline,
                            color: AppColors.secondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                eval.recommendationTitle,
                                style: AppTextStyles.labelMd.copyWith(
                                  color: isDark
                                      ? AppColors.secondaryFixed
                                      : AppColors.secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppStrings.tr('${eval.diagnosisText}\nالإجراء الموصى به: ${eval.recommendedAction}'),
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                  height: 1.55,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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

class _RangeTabChip extends StatelessWidget {
  const _RangeTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10.5,
            color: selected ? Colors.white : AppColors.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ReadingLogTile extends StatelessWidget {
  const _ReadingLogTile({
    required this.badgeValue,
    required this.readingText,
    required this.timeText,
    required this.statusLabel,
    required this.isWarning,
  });

  final String badgeValue;
  final String readingText;
  final String timeText;
  final String statusLabel;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.inverseSurface
            : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isWarning
                  ? const Color(0xFFFED6A7)
                  : const Color(0xFFB3F496),
              shape: BoxShape.circle,
            ),
            child: Text(
              badgeValue,
              style: AppTextStyles.labelSm.copyWith(
                fontWeight: FontWeight.w700,
                color: isWarning
                    ? const Color(0xFF795B36)
                    : AppColors.onPrimaryFixed,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    readingText,
                    style: AppTextStyles.labelMd.copyWith(
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                Text(
                  timeText,
                  style: AppTextStyles.labelSm.copyWith(color: subColor),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: isWarning
                  ? const Color(0xFFFED6A7)
                  : AppColors.badgeSoftGreen,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              statusLabel,
              style: AppTextStyles.labelSm.copyWith(
                color: isWarning
                    ? const Color(0xFF795B36)
                    : AppColors.primaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, size: 18, color: subColor),
        ],
      ),
    );
  }
}

List<String> _chartAxisLabels(List<SensorChartPointModel> points) {
  if (points.length <= 6) {
    return points.map((p) => p.label).toList();
  }
  const maxLabels = 6;
  return List.generate(maxLabels, (i) {
    final idx = ((i * (points.length - 1)) / (maxLabels - 1)).round();
    return points[idx].label;
  });
}

class _SensorAreaChartPainter extends CustomPainter {
  const _SensorAreaChartPainter({
    required this.pointsData,
    required this.fallbackValue,
    this.isAlert = false,
  });

  final List<SensorChartPointModel> pointsData;
  final double fallbackValue;
  final bool isAlert;

  @override
  void paint(Canvas canvas, Size size) {
    final accentColor = isAlert
        ? const Color(0xFFD97706)
        : AppColors.primaryContainer;

    final gridPaint = Paint()
      ..color = AppColors.outlineVariant.withValues(alpha: 0.35)
      ..strokeWidth = 1;

    for (var i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final values = pointsData.length >= 2
        ? pointsData.map((e) => e.value).toList()
        : [fallbackValue, fallbackValue];

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs() < 0.01 ? 1.0 : (maxVal - minVal);

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * (0.04 + 0.92 * (i / (values.length - 1)));
      final norm = (values[i] - minVal) / span;
      final y = size.height * (0.78 - 0.58 * norm);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: 0.32),
          accentColor.withValues(alpha: 0.02),
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8;
    canvas.drawPath(linePath, strokePaint);

    final dotFill = Paint()..color = Colors.white;
    final dotStroke = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (final pt in points) {
      canvas.drawCircle(pt, 4.0, dotFill);
      canvas.drawCircle(pt, 4.0, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SensorAreaChartPainter oldDelegate) =>
      oldDelegate.pointsData != pointsData ||
      oldDelegate.fallbackValue != fallbackValue ||
      oldDelegate.isAlert != isAlert;
}
