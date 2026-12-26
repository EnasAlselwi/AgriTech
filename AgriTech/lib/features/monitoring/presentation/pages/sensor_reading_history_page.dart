import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../services/storage/csv_export_helper.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/iot_models.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Screen 5 — Sensor Reading History (`سجل القراءات السابقة`).
///
/// Retrieves real paginated historical sensor readings from Laravel
/// (`GET /api/v1/sensors/{sensor}/readings`) with date-range filtering,
/// offline SQLite fallback clearly marked as cached, and strict raw ADC
/// presentation for YL-69 (never converted to percentage).
class SensorReadingHistoryPage extends StatefulWidget {
  const SensorReadingHistoryPage({super.key, this.initialSensor});

  final IoTSensorModel? initialSensor;

  @override
  State<SensorReadingHistoryPage> createState() =>
      _SensorReadingHistoryPageState();
}

enum _HistoryRange { all, last24h, last7d, last30d }

class _SensorReadingHistoryPageState extends State<SensorReadingHistoryPage> {
  IoTSensorModel? _sensor;
  bool _initialized = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isExporting = false;
  bool _isFromCache = false;
  DateTime? _cachedAtUtc;
  String? _errorMessage;

  _HistoryRange _selectedRange = _HistoryRange.all;
  final List<SensorReadingModel> _readings = [];
  int _currentPage = 1;
  int _lastPage = 1;
  int _total = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (widget.initialSensor != null) {
        _sensor = widget.initialSensor;
      } else if (arg is IoTSensorModel) {
        _sensor = arg;
      } else if (appState.iotSensors.isNotEmpty) {
        _sensor = appState.iotSensors.first;
      }

      if (_sensor != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadHistory(reset: true);
        });
      }
    }
  }

  Future<void> _exportCsv() async {
    final sensor = _sensor;
    if (sensor == null) return;
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    setState(() => _isExporting = true);
    try {
      final csv = await appState.exportReadingsCsv(
        sensorId: sensor.id,
        from: _fromForRange(_selectedRange),
      );
      final safeSerial = sensor.serialNumber.replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final savedPath = await saveCsvToUserDownloads(
        fileName: 'agritech_${safeSerial}_${DateTime.now().millisecondsSinceEpoch}.csv',
        csvContent: csv,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            isAr
                ? AppStrings.tr('تم حفظ ملف CSV في مجلد التنزيلات:\n$savedPath')
                : 'CSV saved to Downloads:\n$savedPath',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? AppStrings.tr('تعذر تصدير ملف CSV حالياً.')
                : 'Failed to export CSV right now.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Widget _buildLiveChartCard({
    required IoTSensorModel sensor,
    required bool isAr,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subColor,
  }) {
    final ordered = _readings.reversed.toList(growable: false);
    final isYl69 = sensor.isYl69;
    final primaryValues = ordered
        .map(
          (r) => isYl69
              ? r.soilMoistureRawAdc?.toDouble()
              : (r.temperatureC ?? r.airHumidityPercent),
        )
        .whereType<double>()
        .toList(growable: false);
    final secondaryValues = isYl69
        ? const <double>[]
        : ordered
              .map((r) => r.airHumidityPercent)
              .whereType<double>()
              .toList(growable: false);

    if (primaryValues.length < 2) return const SizedBox.shrink();

    final primaryColor = isYl69
        ? const Color(0xFF8D6E63)
        : const Color(0xFFD97706);
    const secondaryColor = Color(0xFF2563EB);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAr
                    ? (isYl69
                          ? AppStrings.tr('مخطط رطوبة التربة الخام (ADC)')
                          : AppStrings.tr('مخطط القراءات الحية (DHT22)'))
                    : (isYl69
                          ? 'Raw Soil Moisture Chart (ADC)'
                          : 'Live Readings Chart (DHT22)'),
                style: AppTextStyles.labelMd.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${primaryValues.length} ${isAr ? 'نقطة' : 'pts'}',
                style: AppTextStyles.labelSm.copyWith(color: subColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 130,
            child: CustomPaint(
              painter: _HistoryTrendChartPainter(
                primaryValues: primaryValues,
                secondaryValues: secondaryValues,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 10, height: 10, color: primaryColor),
                  const SizedBox(width: 4),
                  Text(
                    isYl69
                        ? 'ADC (0-4095)'
                        : (isAr ? 'الحرارة (°C)' : 'Temp (°C)'),
                    style: AppTextStyles.labelSm.copyWith(color: subColor),
                  ),
                ],
              ),
              if (secondaryValues.length >= 2)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 10, height: 10, color: secondaryColor),
                    const SizedBox(width: 4),
                    Text(
                      isAr ? 'الرطوبة (%)' : 'Humidity (%)',
                      style: AppTextStyles.labelSm.copyWith(color: subColor),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  DateTime? _fromForRange(_HistoryRange range) {
    final now = DateTime.now().toUtc();
    return switch (range) {
      _HistoryRange.all => null,
      _HistoryRange.last24h => now.subtract(const Duration(hours: 24)),
      _HistoryRange.last7d => now.subtract(const Duration(days: 7)),
      _HistoryRange.last30d => now.subtract(const Duration(days: 30)),
    };
  }

  Future<void> _loadHistory({required bool reset}) async {
    final sensor = _sensor;
    if (sensor == null) return;
    final appState = AppStateScope.of(context);
    final nextPage = reset ? 1 : _currentPage + 1;

    setState(() {
      if (reset) {
        _isLoading = true;
      } else {
        _isLoadingMore = true;
      }
      _errorMessage = null;
    });

    try {
      final result = await appState.iotRepository.fetchReadingHistory(
        sensor.id,
        page: nextPage,
        perPage: 25,
        from: _fromForRange(_selectedRange),
      );
      if (!mounted) return;
      setState(() {
        if (reset) _readings.clear();
        _readings.addAll(result.readings);
        _currentPage = result.currentPage;
        _lastPage = result.lastPage;
        _total = result.total;
        _isFromCache = result.isFromCache;
        _cachedAtUtc = result.cachedAtUtc;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        _errorMessage = e.localizedMessage(appState.isArabic);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        _errorMessage = appState.isArabic
            ? AppStrings.tr('تعذر تحميل سجل القراءات السابقة.')
            : 'Failed to load historical readings.';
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
        key: const Key('sensor_reading_history_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'سجل القراءات السابقة' : 'Sensor Reading History',
              subtitle: sensor != null
                  ? '${sensor.displayName(isAr)} • ${sensor.serialNumber}'
                  : (isAr ? 'اختر حساساً لعرض سجله' : 'Select a sensor'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: sensor == null
                  ? Center(
                      child: Text(
                        isAr ? 'لا يوجد حساس محدد.' : 'No sensor selected.',
                        style: AppTextStyles.bodyMd.copyWith(color: subColor),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Date range filter chips
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final item in [
                              (_HistoryRange.all, AppStrings.tr('الكل'), 'All'),
                              (_HistoryRange.last24h, AppStrings.tr('24 ساعة'), '24h'),
                              (_HistoryRange.last7d, AppStrings.tr('7 أيام'), '7d'),
                              (_HistoryRange.last30d, AppStrings.tr('30 يوماً'), '30d'),
                            ])
                              ChoiceChip(
                                label: Text(isAr ? item.$2 : item.$3),
                                selected: _selectedRange == item.$1,
                                onSelected: (_) {
                                  if (_selectedRange != item.$1) {
                                    setState(() => _selectedRange = item.$1);
                                    _loadHistory(reset: true);
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: const Key('history_export_csv_button'),
                          onPressed: _isExporting ? null : _exportCsv,
                          icon: Icon(
                            _isExporting
                                ? Icons.hourglass_top
                                : Icons.download_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _isExporting
                                ? (isAr ? 'جاري التصدير...' : 'Exporting...')
                                : (isAr
                                      ? 'تصدير جميع قراءات الحساس (CSV)'
                                      : 'Export All Sensor Readings (CSV)'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!_isLoading && _errorMessage == null)
                          _buildLiveChartCard(
                            sensor: sensor,
                            isAr: isAr,
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textColor: textColor,
                            subColor: subColor,
                          ),

                        if (_isFromCache)
                          Container(
                            key: const Key('history_cache_banner'),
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
                                        ? 'يتم عرض سجل محفوظ محلياً (دون اتصال)${_cachedAtUtc != null ? ' — ${_formatTs(_cachedAtUtc!)}' : ''}'
                                        : 'Showing cached offline history${_cachedAtUtc != null ? ' — ${_formatTs(_cachedAtUtc!)}' : ''}',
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
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_errorMessage != null)
                          Container(
                            key: const Key('history_error_box'),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.errorSoftBackground,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  _errorMessage!,
                                  style: AppTextStyles.bodyMd.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  key: const Key('history_retry_button'),
                                  onPressed: () => _loadHistory(reset: true),
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: Text(
                                    isAr ? 'إعادة المحاولة' : 'Retry',
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_readings.isEmpty)
                          Container(
                            key: const Key('history_empty_state'),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.timeline_outlined,
                                  size: 42,
                                  color: subColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  isAr
                                      ? AppStrings.tr('لا توجد قراءات حتى الآن')
                                      : 'No readings yet',
                                  style: AppTextStyles.labelLg.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAr
                                      ? AppStrings.tr('لم يتم تسجيل أي قراءات تاريخية لهذا الحساس في الفترة المحددة.')
                                      : 'No historical readings have been recorded for this sensor in the selected range.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr
                                    ? AppStrings.tr('إجمالي القراءات: $_total')
                                    : 'Total readings: $_total',
                                style: AppTextStyles.labelMd.copyWith(
                                  color: subColor,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _loadHistory(reset: true),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: Text(isAr ? 'تحديث' : 'Refresh'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          for (final r in _readings)
                            Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _formatTs(r.readingTimestamp),
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: subColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '#${r.id}',
                                        style: AppTextStyles.labelSm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 6,
                                    children: [
                                      if (r.temperatureC != null)
                                        _ValueBadge(
                                          label: isAr ? 'الحرارة' : 'Temp',
                                          value:
                                              '${r.temperatureC!.toStringAsFixed(1)} °C',
                                          color: const Color(0xFFD97706),
                                        ),
                                      if (r.airHumidityPercent != null)
                                        _ValueBadge(
                                          label: isAr
                                              ? AppStrings.tr('رطوبة الهواء')
                                              : 'Air Hum.',
                                          value:
                                              '${r.airHumidityPercent!.toStringAsFixed(1)} %',
                                          color: const Color(0xFF0D9488),
                                        ),
                                      if (r.soilMoistureRawAdc != null)
                                        _ValueBadge(
                                          label: isAr
                                              ? AppStrings.tr('رطوبة التربة (ADC خام)')
                                              : 'Raw Soil ADC',
                                          value:
                                              '${r.soilMoistureRawAdc} ADC',
                                          color: const Color(0xFF2563EB),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          if (_currentPage < _lastPage)
                            OutlinedButton(
                              key: const Key('history_load_more_button'),
                              onPressed: _isLoadingMore
                                  ? null
                                  : () => _loadHistory(reset: false),
                              child: Text(
                                _isLoadingMore
                                    ? (isAr ? 'جاري التحميل...' : 'Loading...')
                                    : (isAr
                                          ? 'تحميل المزيد'
                                          : 'Load More Readings'),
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

  String _formatTs(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }
}

class _ValueBadge extends StatelessWidget {
  const _ValueBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $value',
        style: AppTextStyles.labelMd.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HistoryTrendChartPainter extends CustomPainter {
  const _HistoryTrendChartPainter({
    required this.primaryValues,
    required this.secondaryValues,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final List<double> primaryValues;
  final List<double> secondaryValues;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    _drawSeries(canvas, size, primaryValues, primaryColor);
    if (secondaryValues.length >= 2) {
      _drawSeries(canvas, size, secondaryValues, secondaryColor);
    }
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    Color color,
  ) {
    if (values.length < 2) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = ((values[i] - minV) / span).clamp(0.0, 1.0);
      final y = size.height - (norm * (size.height - 12)) - 6;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _HistoryTrendChartPainter oldDelegate) =>
      oldDelegate.primaryValues != primaryValues ||
      oldDelegate.secondaryValues != secondaryValues;
}
