import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../services/storage/csv_export_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../models/iot_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Screen 1 — Field Sensor Management (`إدارة حساسات الحقول`).
///
/// Displays the farmer's real farms and fields from Laravel, registered sensor
/// counts per field, connected vs. disconnected counts, and actions to register
/// sensors, open sensor details, or connect ESP32 boards.
class FieldSensorManagementPage extends StatefulWidget {
  const FieldSensorManagementPage({super.key});

  @override
  State<FieldSensorManagementPage> createState() =>
      _FieldSensorManagementPageState();
}

class _FieldSensorManagementPageState extends State<FieldSensorManagementPage> {
  bool _initialized = false;
  bool _isExportingAll = false;

  Future<void> _exportAllCsv(AppState appState) async {
    final isAr = appState.isArabic;
    setState(() => _isExportingAll = true);
    try {
      final csv = await appState.exportReadingsCsv();
      final savedPath = await saveCsvToUserDownloads(
        fileName: 'agritech_all_readings_${DateTime.now().millisecondsSinceEpoch}.csv',
        csvContent: csv,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            isAr
                ? AppStrings.tr('تم حفظ جميع القراءات في مجلد التنزيلات:\n$savedPath')
                : 'Saved all readings to Downloads:\n$savedPath',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تعذر تصدير ملف CSV حالياً.' : 'Failed to export CSV.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingAll = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      if (!appState.isLoadingIoT &&
          appState.iotSensors.isEmpty &&
          appState.currentUser != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) appState.refreshIoTData();
        });
      }
    }
  }

  List<IoTSensorModel> _sensorsForField(AppState appState, FieldModel field) {
    final fid = int.tryParse(field.id);
    if (fid == null) return const [];
    return appState.iotSensors
        .where((s) => s.fieldId == fid)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    final totalSensors = appState.iotSensors.length;
    final connectedCount = appState.iotSensors.where((s) => s.isConnected).length;
    final disconnectedCount = totalSensors - connectedCount;

    return Directionality(
      textDirection: appState.textDirection,
      child: Scaffold(
        key: const Key('field_sensor_management_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'إدارة حساسات الحقول' : 'Field Sensor Management',
              subtitle: isAr
                  ? 'ربط الحساسات ووحدات ESP32 بالحقول الزراعية'
                  : 'Manage field-assigned sensors and ESP32 boards',
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (appState.iotDataFromCache)
                    _OfflineCacheBanner(
                      isAr: isAr,
                      cachedAtUtc: appState.iotLastSyncedUtc,
                    ),
                  if (appState.isLoadingIoT)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  if (appState.iotErrorMessage != null)
                    Container(
                      key: const Key('iot_error_banner'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorSoftBackground,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              appState.iotErrorMessage!,
                              style: AppTextStyles.bodySm.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: appState.refreshIoTData,
                            child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                          ),
                        ],
                      ),
                    ),

                  // KPI Summary Row
                  Row(
                    children: [
                      Expanded(
                        child: _KpiTile(
                          label: isAr ? 'إجمالي الحساسات' : 'Registered',
                          value: '$totalSensors',
                          color: AppColors.primary,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          subColor: subColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: isAr ? 'متصلة' : 'Connected',
                          value: '$connectedCount',
                          color: AppColors.primaryContainer,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          subColor: subColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: isAr ? 'غير متصلة' : 'Disconnected',
                          value: '$disconnectedCount',
                          color: AppColors.error,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          subColor: subColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Action Buttons Row
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('open_register_sensor_button'),
                          onPressed: () async {
                            await Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.registerSensor);
                            if (mounted) await appState.refreshIoTData();
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: Text(
                            isAr ? 'تسجيل حساس' : 'Register Sensor',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('open_esp32_connect_button'),
                          onPressed: () {
                            Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.esp32Connect);
                          },
                          icon: const Icon(Icons.bluetooth_searching, size: 18),
                          label: Text(
                            isAr ? 'ربط ESP32' : 'Connect ESP32',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        key: const Key('export_all_readings_csv_button'),
                        onPressed: _isExportingAll
                            ? null
                            : () => _exportAllCsv(appState),
                        icon: Icon(
                          _isExportingAll
                              ? Icons.hourglass_top
                              : Icons.download_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _isExportingAll
                              ? (isAr ? 'جاري التصدير...' : 'Exporting...')
                              : (isAr
                                    ? 'تصدير جميع القراءات (CSV)'
                                    : 'Export All CSV'),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('refresh_iot_sensors_button'),
                        onPressed: appState.isLoadingIoT
                            ? null
                            : appState.refreshIoTData,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(
                          isAr ? 'تحديث البيانات' : 'Refresh',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  if (appState.farms.isEmpty)
                    _EmptyBox(
                      icon: Icons.yard_outlined,
                      message: isAr
                          ? AppStrings.tr('لا توجد مزارع مسجلة بعد. أضف مزرعة وحقولاً أولاً لربط الحساسات.')
                          : 'No farms registered yet. Add a farm and fields first to assign sensors.',
                      cardBg: cardBg,
                      borderColor: borderColor,
                      subColor: subColor,
                    )
                  else
                    for (final farm in appState.farms) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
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
                                const Icon(
                                  Icons.yard_outlined,
                                  color: AppColors.primaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        farm.name,
                                        style: AppTextStyles.labelLg.copyWith(
                                          color: textColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        farm.location,
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            if (farm.fields.isEmpty)
                              Text(
                                isAr
                                    ? AppStrings.tr('لا توجد حقول في هذه المزرعة بعد.')
                                    : 'No fields added to this farm yet.',
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              )
                            else
                              for (final field in farm.fields) ...[
                                Builder(
                                  builder: (_) {
                                    final fieldSensors = _sensorsForField(
                                      appState,
                                      field,
                                    );
                                    final fieldConnected = fieldSensors
                                        .where((s) => s.isConnected)
                                        .length;
                                    final fieldDisconnected =
                                        fieldSensors.length - fieldConnected;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.onSurface
                                            : AppColors.surfaceContainerLow,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  field.name,
                                                  style: AppTextStyles.labelMd
                                                      .copyWith(
                                                        color: textColor,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              Text(
                                                isAr
                                                    ? AppStrings.tr('${fieldSensors.length} حساس')
                                                    : '${fieldSensors.length} sensors',
                                                style: AppTextStyles.labelSm
                                                    .copyWith(
                                                      color: AppColors.primary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            isAr
                                                ? AppStrings.tr('متصل: $fieldConnected • غير متصل: $fieldDisconnected')
                                                : 'Connected: $fieldConnected • Disconnected: $fieldDisconnected',
                                            style: AppTextStyles.labelSm
                                                .copyWith(color: subColor),
                                          ),
                                          if (fieldSensors.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            for (final sensor in fieldSensors)
                                              ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                dense: true,
                                                leading: Icon(
                                                  sensor.isYl69
                                                      ? Icons.water_drop_outlined
                                                      : Icons.device_thermostat,
                                                  color: sensor.isConnected
                                                      ? AppColors
                                                            .primaryContainer
                                                      : subColor,
                                                ),
                                                title: Text(
                                                  sensor.displayName(isAr),
                                                  style: AppTextStyles.labelMd
                                                      .copyWith(
                                                        color: textColor,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                                subtitle: Text(
                                                  '${sensor.serialNumber} • ${sensor.localizedConnectionState(isAr)}',
                                                  style: AppTextStyles.labelSm
                                                      .copyWith(
                                                        color: subColor,
                                                      ),
                                                ),
                                                trailing: const Icon(
                                                  Icons.chevron_right,
                                                ),
                                                onTap: () {
                                                  Navigator.of(
                                                    context,
                                                  ).pushNamed(
                                                    AppRoutes.iotSensorDetails,
                                                    arguments: sensor,
                                                  );
                                                },
                                              ),
                                          ],
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.cardBg,
    required this.borderColor,
    required this.subColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color cardBg;
  final Color borderColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.headlineSm.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSm.copyWith(color: subColor),
          ),
        ],
      ),
    );
  }
}

class _OfflineCacheBanner extends StatelessWidget {
  const _OfflineCacheBanner({required this.isAr, this.cachedAtUtc});

  final bool isAr;
  final DateTime? cachedAtUtc;

  @override
  Widget build(BuildContext context) {
    final ts = cachedAtUtc?.toLocal().toString().substring(0, 16) ?? '—';
    return Container(
      key: const Key('iot_offline_cache_banner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 18, color: Color(0xFFB45309)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isAr
                  ? AppStrings.tr('وضع عدم الاتصال — عرض آخر بيانات محفوظة ($ts)')
                  : 'Offline / Cached data — last synced $ts',
              style: AppTextStyles.labelSm.copyWith(
                color: const Color(0xFFB45309),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox({
    required this.icon,
    required this.message,
    required this.cardBg,
    required this.borderColor,
    required this.subColor,
  });

  final IconData icon;
  final String message;
  final Color cardBg;
  final Color borderColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: subColor),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd.copyWith(color: subColor),
          ),
        ],
      ),
    );
  }
}
