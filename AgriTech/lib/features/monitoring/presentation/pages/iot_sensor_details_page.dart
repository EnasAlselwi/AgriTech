import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/iot_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Screen 4 — Database-Driven Sensor Details (`تفاصيل الحساس`).
///
/// Displays real metadata, field & ESP32 controller assignment, actual
/// connection state, latest measurement (strictly raw ADC for YL-69 — never %),
/// explicit empty state ("لا توجد قراءات حتى الآن") when no reading exists, and
/// live operational status updates via Laravel API.
class IoTSensorDetailsPage extends StatefulWidget {
  const IoTSensorDetailsPage({super.key, this.initialSensor});

  final IoTSensorModel? initialSensor;

  @override
  State<IoTSensorDetailsPage> createState() => _IoTSensorDetailsPageState();
}

class _IoTSensorDetailsPageState extends State<IoTSensorDetailsPage> {
  IoTSensorModel? _sensor;
  bool _initialized = false;
  bool _isLoading = false;
  bool _isUpdatingStatus = false;
  bool _isFromCache = false;
  DateTime? _cachedAtUtc;
  String? _errorMessage;

  @override
  void didUpdateWidget(covariant IoTSensorDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSensor != null &&
        widget.initialSensor != oldWidget.initialSensor) {
      _sensor = widget.initialSensor;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      final routeArg = ModalRoute.of(context)?.settings.arguments;
      if (widget.initialSensor != null) {
        _sensor = widget.initialSensor;
      } else if (routeArg is IoTSensorModel) {
        _sensor = routeArg;
      } else if (routeArg is int) {
        for (final s in appState.iotSensors) {
          if (s.id == routeArg) {
            _sensor = s;
            break;
          }
        }
      } else if (appState.iotSensors.isNotEmpty) {
        _sensor = appState.iotSensors.first;
      }

      if (_sensor != null && appState.currentUser != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _refreshSensor();
        });
      }
    }
  }

  Future<void> _refreshSensor() async {
    final current = _sensor;
    if (current == null) return;
    final appState = AppStateScope.of(context);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await appState.iotRepository.fetchSensorDetails(current.id);
      if (!mounted) return;
      setState(() {
        _sensor = result.data;
        _isFromCache = result.isFromCache;
        _cachedAtUtc = result.cachedAtUtc;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.localizedMessage(appState.isArabic);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = appState.isArabic
            ? AppStrings.tr('تعذر تحديث بيانات الحساس من الخادم.')
            : 'Unable to refresh sensor details from server.';
      });
    }
  }

  Future<void> _changeStatus(String newStatus) async {
    final current = _sensor;
    if (current == null || current.status == newStatus) return;
    final appState = AppStateScope.of(context);
    setState(() {
      _isUpdatingStatus = true;
      _errorMessage = null;
    });
    try {
      final updated = await appState.updateFieldSensor(
        sensorId: current.id,
        status: newStatus,
      );
      if (!mounted) return;
      setState(() {
        _sensor = updated;
        _isUpdatingStatus = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isUpdatingStatus = false;
        _errorMessage = e.localizedMessage(appState.isArabic);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isUpdatingStatus = false;
        _errorMessage = appState.isArabic
            ? AppStrings.tr('تعذر تحديث حالة الحساس.')
            : 'Failed to update sensor status.';
      });
    }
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

    final sensor = _sensor;

    return Directionality(
      textDirection: appState.textDirection,
      child: Scaffold(
        key: const Key('iot_sensor_details_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: sensor != null
                  ? sensor.displayName(isAr)
                  : (isAr ? 'تفاصيل الحساس' : 'Sensor Details'),
              subtitle: sensor != null
                  ? '${sensor.sensorType} • ${sensor.serialNumber}'
                  : (isAr ? 'لا يوجد حساس محدد' : 'No sensor selected'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: sensor == null
                  ? Column(
                      children: [
                        Icon(
                          Icons.sensors_off_outlined,
                          size: 48,
                          color: subColor,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isAr
                              ? AppStrings.tr('لا توجد بيانات حساس للعرض.')
                              : 'No sensor selected.',
                          style: AppTextStyles.bodyMd.copyWith(color: subColor),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isFromCache)
                          Container(
                            key: const Key('sensor_details_cache_banner'),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.cloud_off_outlined,
                                  size: 18,
                                  color: Color(0xFFB45309),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'بيانات محفوظة محلياً (دون اتصال)${_cachedAtUtc != null ? ' — آخر مزامنة ${_formatTs(_cachedAtUtc!)}' : ''}'
                                        : 'Showing cached offline data${_cachedAtUtc != null ? ' — synced ${_formatTs(_cachedAtUtc!)}' : ''}',
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: const Color(0xFF92400E),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_isLoading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(minHeight: 3),
                          ),
                        if (_errorMessage != null)
                          Container(
                            key: const Key('sensor_details_error_banner'),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.errorSoftBackground,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: AppColors.error,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: AppColors.error,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _refreshSensor,
                                  child: Text(isAr ? 'إعادة' : 'Retry'),
                                ),
                              ],
                            ),
                          ),

                        // 1. Latest Real Reading Card
                        Container(
                          key: const Key('sensor_latest_reading_card'),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: sensor.isConnected
                                  ? AppColors.primaryContainer
                                  : borderColor,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    isAr ? 'آخر قراءة فعلية' : 'Latest Reading',
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  _ConnectionPill(
                                    label: sensor.localizedConnectionState(isAr),
                                    connected: sensor.isConnected,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              if (sensor.latestReading == null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.hourglass_empty_rounded,
                                        size: 36,
                                        color: subColor,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        isAr
                                            ? AppStrings.tr('لا توجد قراءات حتى الآن')
                                            : 'No readings yet',
                                        key: const Key(
                                          'sensor_no_readings_text',
                                        ),
                                        style: AppTextStyles.labelLg.copyWith(
                                          color: textColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        isAr
                                            ? AppStrings.tr('ستظهر القراءات فور إرسال وحدة ESP32 أول قراءة معتمدة للخادم.')
                                            : 'Readings will appear once the ESP32 board submits an authenticated reading.',
                                        textAlign: TextAlign.center,
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                _buildLatestReadingValues(
                                  sensor: sensor,
                                  reading: sensor.latestReading!,
                                  isAr: isAr,
                                  textColor: textColor,
                                  subColor: subColor,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 2. Hardware & Assignment Metadata Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isAr
                                    ? AppStrings.tr('بيانات الحساس والربط')
                                    : 'Sensor & Assignment Details',
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Divider(height: 18),
                              _MetaRow(
                                label: isAr ? 'نوع الحساس' : 'Sensor Type',
                                value: sensor.sensorType,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'الرقم التسلسلي' : 'Serial Number',
                                value: sensor.serialNumber,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'وحدة القياس' : 'Unit of Measure',
                                value: sensor.unitOfMeasure,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'المزرعة' : 'Farm',
                                value: sensor.farmName.isNotEmpty
                                    ? sensor.farmName
                                    : '—',
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'الحقل المعين' : 'Assigned Field',
                                value: sensor.fieldName.isNotEmpty
                                    ? sensor.fieldName
                                    : '#${sensor.fieldId}',
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'وحدة ESP32' : 'ESP32 Controller',
                                value: sensor.deviceCode.isNotEmpty
                                    ? sensor.deviceCode
                                    : '#${sensor.deviceId}',
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              _MetaRow(
                                label: isAr ? 'آخر اتصال' : 'Last Communication',
                                value: sensor.lastSeenAt != null
                                    ? _formatTs(sensor.lastSeenAt!)
                                    : (isAr ? 'لم يتصل بعد' : 'Never'),
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 3. Operational Status Selector
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isAr ? 'حالة التشغيل' : 'Operational Status',
                                style: AppTextStyles.labelMd.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final opt in [
                                    ('active', AppStrings.tr('نشط'), 'Active'),
                                    ('inactive', AppStrings.tr('غير نشط'), 'Inactive'),
                                    ('maintenance', AppStrings.tr('صيانة'), 'Maintenance'),
                                  ])
                                    ChoiceChip(
                                      label: Text(isAr ? opt.$2 : opt.$3),
                                      selected: sensor.status == opt.$1,
                                      onSelected: _isUpdatingStatus
                                          ? null
                                          : (_) => _changeStatus(opt.$1),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 4. Actions
                        ElevatedButton.icon(
                          key: const Key('open_reading_history_button'),
                          onPressed: () => Navigator.of(context).pushNamed(
                            AppRoutes.sensorReadingHistory,
                            arguments: sensor,
                          ),
                          icon: const Icon(Icons.history, size: 18),
                          label: Text(
                            isAr
                                ? AppStrings.tr('عرض سجل القراءات السابقة')
                                : 'View Reading History',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isLoading ? null : _refreshSensor,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: Text(isAr ? 'تحديث' : 'Refresh'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(
                                  context,
                                ).pushNamed(AppRoutes.esp32Connect),
                                icon: const Icon(
                                  Icons.bluetooth_connected,
                                  size: 18,
                                ),
                                label: Text(isAr ? 'ربط ESP32' : 'ESP32'),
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
    );
  }

  Widget _buildLatestReadingValues({
    required IoTSensorModel sensor,
    required SensorReadingModel reading,
    required bool isAr,
    required Color textColor,
    required Color subColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            if (reading.temperatureC != null)
              _ReadingChip(
                icon: Icons.device_thermostat,
                color: const Color(0xFFD97706),
                label: isAr ? 'درجة الحرارة' : 'Temperature',
                value: '${reading.temperatureC!.toStringAsFixed(1)} °C',
              ),
            if (reading.airHumidityPercent != null)
              _ReadingChip(
                icon: Icons.water_damage_outlined,
                color: const Color(0xFF0D9488),
                label: isAr ? 'رطوبة الهواء' : 'Air Humidity',
                value: '${reading.airHumidityPercent!.toStringAsFixed(1)} %',
              ),
            if (reading.soilMoistureRawAdc != null)
              _ReadingChip(
                icon: Icons.water_drop_outlined,
                color: const Color(0xFF2563EB),
                label: isAr ? 'رطوبة التربة (ADC خام)' : 'Soil Moisture (Raw ADC)',
                value: '${reading.soilMoistureRawAdc} ADC',
              ),
          ],
        ),
        if (sensor.isYl69 || reading.soilMoistureRawAdc != null) ...[
          const SizedBox(height: 10),
          Text(
            isAr
                ? AppStrings.tr('قيمة YL-69 هي قراءة ADC رقمية خام (0–4095) ولا تُحوَّل إلى نسبة مئوية.')
                : 'YL-69 reports an uncalibrated raw 12-bit ADC value (0–4095) and is never converted to a percentage.',
            style: AppTextStyles.labelSm.copyWith(color: subColor),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '${isAr ? 'وقت القراءة' : 'Recorded at'}: ${_formatTs(reading.readingTimestamp)}',
          style: AppTextStyles.labelSm.copyWith(color: subColor),
        ),
      ],
    );
  }

  String _formatTs(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({required this.label, required this.connected});

  final String label;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: connected ? AppColors.badgeSoftGreen : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSm.copyWith(
          color:
              connected ? AppColors.primaryContainer : const Color(0xFFB45309),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ReadingChip extends StatelessWidget {
  const _ReadingChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelSm.copyWith(color: color),
              ),
              Text(
                value,
                style: AppTextStyles.headlineSm.copyWith(
                  fontSize: 18,
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
  });

  final String label;
  final String value;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: AppTextStyles.bodySm.copyWith(color: subColor),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.labelMd.copyWith(
                color: textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
