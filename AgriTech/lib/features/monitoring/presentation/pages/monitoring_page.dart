import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/iot_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Screen 5: Agricultural Monitoring (`المراقبة الزراعية`) — Faithful implementation of `agritech_3`.
class MonitoringPage extends StatelessWidget {
  const MonitoringPage({super.key});

  void _showFarmSelectorSheet(BuildContext context, AppState appState) {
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
          textDirection: Directionality.of(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(AppStrings.of(context).tr('اختر المزرعة للمراقبة'),
                  style: AppTextStyles.headlineSm.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ...List.generate(appState.farms.length, (index) {
                  final farm = appState.farms[index];
                  final isSelected = index == appState.selectedFarmIndex;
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
                      leading: const Icon(
                        Icons.yard_outlined,
                        color: AppColors.primaryContainer,
                      ),
                      title: Text(
                        farm.name,
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        farm.regionSubtitle,
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primaryContainer,
                            )
                          : null,
                      onTap: () {
                        appState.selectFarm(index);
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
    if (appState.farms.isEmpty) {
      return Directionality(
        textDirection: Directionality.of(context),
        child: Scaffold(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? AppColors.onSurface
              : AppColors.authBannerBackground,
          bottomNavigationBar: const AgriTechBottomNav(
            currentTab: AgriTechNavTab.monitoring,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgriTechInternalHeader(
                title: AppStrings.of(context).tr('المراقبة الحية'),
                subtitle: AppStrings.of(context).tr('لا توجد مزارع مسجلة بعد'),
              ),
              AgriTechWhiteSheetContainer(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.sensors_off_outlined, size: 54, color: AppColors.outlineVariant),
                    const SizedBox(height: 12),
                    Text(AppStrings.of(context).tr('أضف مزرعة أولاً لبدء عرض الحساسات والقراءات الحية.'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMd,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pushNamed(AppRoutes.myFarms),
                      child: Text(AppStrings.of(context).tr('الانتقال إلى مزارعي')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final selectedFarm = appState.farms[appState.selectedFarmIndex];
    final isAuthenticated = appState.currentUser != null;
    final selectedFarmIntId = int.tryParse(selectedFarm.id);
    final selectedFieldIds = selectedFarm.fields
        .map((f) => int.tryParse(f.id))
        .whereType<int>()
        .toSet();
    final List<IoTSensorModel> realFarmSensors = isAuthenticated
        ? appState.iotSensors
            .where(
              (s) =>
                  (selectedFarmIntId != null &&
                      s.farmId == selectedFarmIntId) ||
                  selectedFieldIds.contains(s.fieldId),
            )
            .toList(growable: false)
        : const <IoTSensorModel>[];
    final farmSensors = appState.sensors
        .where((s) => s.farmName == selectedFarm.name)
        .toList();
    final totalSensors = isAuthenticated
        ? realFarmSensors.length
        : farmSensors.length;
    final onlineSensors = isAuthenticated
        ? realFarmSensors.where((s) => s.isConnected).length
        : farmSensors.where((s) => s.isOnline).length;
    final alertSensors = isAuthenticated
        ? realFarmSensors.where((s) => s.status != 'active').length
        : farmSensors
              .where((s) => s.evaluateReading().state != 'normal')
              .length;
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

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.of(context).tr('المراقبة الزراعية'),
              subtitle: AppStrings.of(context).tr('تابع حالة الحساسات والقراءات الحالية'),
              replaceSettingsWithBackWhenCanPop: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. المزرعة المحددة ---
                  Text(AppStrings.of(context).tr('المزرعة المحددة'),
                    style: AppTextStyles.labelSm.copyWith(color: subColor),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    key: const Key('monitoring_farm_selector'),
                    onTap: () => _showFarmSelectorSheet(context, appState),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(14),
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
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.yard_outlined,
                              color: AppColors.primaryContainer,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        selectedFarm.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.labelLg.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.badgeSoftGreen,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(AppStrings.of(context).tr('نشطة'),
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: AppColors.primaryContainer,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  selectedFarm.regionSubtitle,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.inverseSurface
                                  : AppColors.surfaceContainerLow,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.expand_more,
                              color: subColor,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // --- 2. ملخص المراقبة ---
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        AppStrings.of(context).tr('ملخص المراقبة'),
                        style: AppTextStyles.headlineSm.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Text(
                        AppStrings.of(context).tr('$onlineSensors مستشعر نشط'),
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _MonitoringSummaryItem(
                              icon: Icons.sensors,
                              iconColor: AppColors.primaryContainer,
                              iconBg: AppColors.badgeSoftGreen,
                              value: '$totalSensors',
                              label: AppStrings.of(context).tr('إجمالي الحساسات'),
                              textColor: textColor,
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _MonitoringSummaryItem(
                              icon: Icons.wifi,
                              iconColor: const Color(0xFF15803D),
                              iconBg: AppColors.badgeSoftGreen,
                              value: '$onlineSensors',
                              label: AppStrings.of(context).tr('متصلة'),
                              textColor: const Color(0xFF15803D),
                              subColor: subColor,
                            ),
                          ),
                          VerticalDivider(color: borderColor, width: 1),
                          Expanded(
                            child: _MonitoringSummaryItem(
                              icon: Icons.wifi_off_outlined,
                              iconColor: const Color(0xFFD97706),
                              iconBg: const Color(0xFFFEF3C7),
                              value: '$alertSensors',
                              label: AppStrings.of(context).tr('تنبيهات'),
                              textColor: const Color(0xFFB45309),
                              subColor: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- Quick IoT Sensor & ESP32 Actions ---
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('monitoring_field_sensors_button'),
                          onPressed: () => Navigator.of(
                            context,
                          ).pushNamed(AppRoutes.fieldSensors),
                          icon: const Icon(Icons.sensors, size: 18),
                          label: Text(
                            appState.isArabic
                                ? 'حساسات الحقول'
                                : 'Field Sensors',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('monitoring_esp32_connect_button'),
                          onPressed: () => Navigator.of(
                            context,
                          ).pushNamed(AppRoutes.esp32Connect),
                          icon: const Icon(
                            Icons.bluetooth_connected,
                            size: 18,
                          ),
                          label: Text(
                            appState.isArabic ? 'ربط ESP32' : 'ESP32',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // --- 3. القراءات الحالية ---
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        AppStrings.of(context).tr('القراءات الحالية'),
                        style: AppTextStyles.headlineSm.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.badgeSoftGreen,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    AppStrings.of(context).tr('محدث تلقائيًا'),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: AppColors.primaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppStrings.of(context).tr('الآن'),
                            style: AppTextStyles.bodySm.copyWith(
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (isAuthenticated && realFarmSensors.isEmpty)
                    Container(
                      key: const Key('monitoring_real_empty_sensors'),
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
                              Icon(
                                Icons.sensors_off_outlined,
                                color: subColor,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  appState.isArabic
                                      ? 'لا توجد قراءات حتى الآن — سجّل حساساً واربطه بحقل للبدء.'
                                      : 'No readings yet — register a sensor and assign it to a field to begin.',
                                  style: AppTextStyles.bodyMd.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            key: const Key('monitoring_register_sensor_cta'),
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.registerSensor),
                            icon: const Icon(Icons.add_circle_outline, size: 18),
                            label: Text(
                              appState.isArabic
                                  ? 'تسجيل وتعيين حساس جديد'
                                  : 'Register & Assign Sensor',
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (isAuthenticated)
                    ...List.generate(realFarmSensors.length, (i) {
                      final sensor = realFarmSensors[i];
                      final isYl69 = sensor.isYl69;
                      final latest = sensor.latestReading;
                      final icon = isYl69
                          ? Icons.water_drop_outlined
                          : Icons.device_thermostat;
                      final iconColor = isYl69
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFD97706);
                      final iconBg = isYl69
                          ? const Color(0xFFDBEAFE)
                          : const Color(0xFFFEF3C7);
                      final displayValue = latest == null
                          ? '—'
                          : isYl69
                              ? '${latest.soilMoistureRawAdc ?? '—'}'
                              : (latest.temperatureC != null
                                    ? latest.temperatureC!.toStringAsFixed(1)
                                    : (latest.airHumidityPercent != null
                                          ? latest.airHumidityPercent!
                                                .toStringAsFixed(1)
                                          : '—'));
                      final displayUnit = latest == null
                          ? ''
                          : isYl69
                              ? 'ADC'
                              : (latest.temperatureC != null ? '°C' : '%');
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: i == realFarmSensors.length - 1 ? 0 : 12,
                        ),
                        child: _SensorReadingDetailCard(
                          icon: icon,
                          iconColor: iconColor,
                          iconBg: iconBg,
                          title: sensor.displayName(appState.isArabic),
                          subtitle:
                              '${sensor.fieldName.isNotEmpty ? sensor.fieldName : '#${sensor.fieldId}'} • ${sensor.deviceCode}',
                          connectionBadge:
                              sensor.localizedConnectionState(appState.isArabic),
                          isWarning: !sensor.isConnected,
                          value: displayValue,
                          unit: displayUnit,
                          timeAgo: latest != null
                              ? latest.readingTimestamp
                                    .toLocal()
                                    .toString()
                                    .substring(0, 16)
                              : (appState.isArabic
                                    ? 'لا توجد قراءات حتى الآن'
                                    : 'No readings yet'),
                          statusNote: latest != null
                              ? latest.formattedSummary(appState.isArabic)
                              : (appState.isArabic
                                    ? 'لا توجد قراءات حتى الآن'
                                    : 'No readings yet'),
                          statusPill: sensor.localizedStatus(appState.isArabic),
                          onTap: () => Navigator.of(context).pushNamed(
                            AppRoutes.iotSensorDetails,
                            arguments: sensor,
                          ),
                        ),
                      );
                    })
                  else if (farmSensors.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.sensors_off_outlined,
                            color: subColor,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(AppStrings.of(context).tr('لا توجد قراءات حساسات مسجلة لهذه المزرعة بعد.'),
                              style: AppTextStyles.bodyMd.copyWith(
                                color: subColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(farmSensors.length, (i) {
                      final sensor = farmSensors[i];
                      final eval = sensor.evaluateReading();
                      final isWarning = eval.state != 'normal';
                      final globalIdx = appState.sensors.indexOf(sensor);
                      final icon = switch (sensor.iconType) {
                        'temp' => Icons.device_thermostat,
                        'soil' => Icons.water_drop_outlined,
                        _ => Icons.water_damage_outlined,
                      };
                      final iconColor = switch (sensor.iconType) {
                        'temp' => const Color(0xFFD97706),
                        'soil' => const Color(0xFF2563EB),
                        _ => const Color(0xFF0D9488),
                      };
                      final iconBg = switch (sensor.iconType) {
                        'temp' => const Color(0xFFFEF3C7),
                        'soil' => const Color(0xFFDBEAFE),
                        _ => const Color(0xFFCCFBF1),
                      };
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: i == farmSensors.length - 1 ? 0 : 12,
                        ),
                        child: _SensorReadingDetailCard(
                          icon: icon,
                          iconColor: iconColor,
                          iconBg: iconBg,
                          title: sensor.shortName,
                          subtitle: sensor.name,
                          connectionBadge: AppStrings.of(context).tr(
                            isWarning ? 'يحتاج انتباه' : 'متصل',
                          ),
                          isWarning: isWarning,
                          value: sensor.currentValue,
                          unit: sensor.unit,
                          timeAgo: sensor.lastUpdated,
                          statusNote: eval.diagnosisText,
                          statusPill: AppStrings.of(context).tr(
                            isWarning ? 'تنبيه' : 'طبيعي',
                          ),
                          onTap: () {
                            if (globalIdx >= 0) {
                              appState.selectSensor(globalIdx);
                            }
                            Navigator.of(context).pushNamed(
                              AppRoutes.sensorDetails,
                            );
                          },
                        ),
                      );
                    }),

                  const SizedBox(height: 18),

                  // --- 4. عرض سجل القراءات السابقة ---
                  InkWell(
                    key: const Key('monitoring_history_button'),
                    onTap: () {
                      if (!isAuthenticated) {
                        Navigator.of(context).pushNamed(
                          AppRoutes.sensorDetails,
                        );
                        return;
                      }
                      if (realFarmSensors.length == 1) {
                        Navigator.of(context).pushNamed(
                          AppRoutes.sensorReadingHistory,
                          arguments: realFarmSensors.first,
                        );
                        return;
                      }
                      Navigator.of(context).pushNamed(
                        AppRoutes.fieldSensors,
                        arguments: <String, Object?>{
                          'farm_id': selectedFarmIntId,
                          'farm_index': appState.selectedFarmIndex,
                          'field_ids': selectedFieldIds.toList(growable: false),
                          'sensor_ids': realFarmSensors
                              .map((s) => s.id)
                              .toList(growable: false),
                        },
                      );
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.primaryContainer.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.badgeSoftGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.timeline,
                              color: AppColors.primaryContainer,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(AppStrings.of(context).tr('عرض سجل القراءات السابقة'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right, color: subColor, size: 22),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 5. التوصيات الزراعية الذكية ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.primaryContainer.withValues(
                          alpha: 0.45,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.psychology_outlined,
                                color: AppColors.primaryContainer,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(AppStrings.of(context).tr('التوصيات الزراعية الذكية'),
                                    style: AppTextStyles.headlineSm.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(AppStrings.of(context).tr('اطلع على الإجراءات المقترحة وجدولة الري بناءً على تحليلات الحساسات اللحظية.'),
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          key: const Key('monitoring_recommendations_button'),
                          onPressed: () => Navigator.of(
                            context,
                          ).pushNamed(AppRoutes.recommendations),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  AppStrings.of(context).tr('عرض التوصيات والمهام'),
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelLg.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.arrow_forward,
                                size: 18,
                                color: Colors.white,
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

class _MonitoringSummaryItem extends StatelessWidget {
  const _MonitoringSummaryItem({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.value,
    required this.label,
    required this.textColor,
    required this.subColor,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String value;
  final String label;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(color: subColor),
        ),
      ],
    );
  }
}

class _SensorReadingDetailCard extends StatelessWidget {
  const _SensorReadingDetailCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.connectionBadge,
    required this.isWarning,
    required this.value,
    required this.unit,
    required this.timeAgo,
    required this.statusNote,
    required this.statusPill,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final String connectionBadge;
  final bool isWarning;
  final String value;
  final String unit;
  final String timeAgo;
  final String statusNote;
  final String statusPill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.onSurface
              : AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isWarning
                ? const Color(0xFFFDE68A)
                : (isDark
                      ? AppColors.onSurfaceVariant
                      : AppColors.borderOutline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.labelLg.copyWith(
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodySm.copyWith(color: subColor),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            unit,
                            style: AppTextStyles.labelSm.copyWith(
                              color: subColor,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            value,
                            style: AppTextStyles.headlineMd.copyWith(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: isWarning
                                  ? const Color(0xFFB45309)
                                  : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      timeAgo,
                      style: AppTextStyles.labelSm.copyWith(
                        fontSize: 10.5,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        isWarning
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline,
                        size: 16,
                        color: isWarning
                            ? const Color(0xFFD97706)
                            : AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          statusNote,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySm.copyWith(color: subColor),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isWarning
                        ? const Color(0xFFFEF3C7)
                        : AppColors.badgeSoftGreen,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    statusPill,
                    style: AppTextStyles.labelSm.copyWith(
                      color: isWarning
                          ? const Color(0xFFB45309)
                          : AppColors.primaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
