import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 2 — Register & Assign Sensor (`تسجيل وربط حساس بحقل`).
///
/// Enforces selecting Farm -> Field (required), Sensor Type (DHT22 / YL-69),
/// Serial Number, ESP32 Controller (with inline board registration), and Status.
class RegisterSensorPage extends StatefulWidget {
  const RegisterSensorPage({super.key});

  @override
  State<RegisterSensorPage> createState() => _RegisterSensorPageState();
}

class _RegisterSensorPageState extends State<RegisterSensorPage> {
  final _serialCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String? _selectedFarmId;
  int? _selectedFieldId;
  String? _selectedSensorTypeCode;
  int? _selectedDeviceId;
  String _selectedStatus = 'active';
  bool _isSaving = false;
  String? _errorMsg;
  bool _initialized = false;
  bool _serialManuallyEdited = false;

  String _suggestSerialNumber(AppState appState, String? typeCode) {
    final prefix = switch ((typeCode ?? '').toUpperCase().trim()) {
      'DHT22' => 'DHT22',
      'YL-69' => 'YL69',
      _ => (typeCode ?? 'SNS').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), ''),
    };
    final existing = appState.iotSensors
        .map((s) => s.serialNumber.toUpperCase().trim())
        .toSet();
    for (var i = 1; i <= 999; i++) {
      final candidate = '$prefix-${i.toString().padLeft(3, '0')}';
      if (!existing.contains(candidate)) return candidate;
    }
    return '$prefix-001';
  }

  void _applySuggestedSerial(AppState appState, String? typeCode, {bool force = false}) {
    if (!force && _serialManuallyEdited && _serialCtrl.text.trim().isNotEmpty) {
      return;
    }
    _serialCtrl.text = _suggestSerialNumber(appState, typeCode);
    _serialManuallyEdited = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      if (appState.farms.isNotEmpty) {
        _selectedFarmId = appState.farms.first.id;
      }
      if (appState.iotSensorTypes.isNotEmpty) {
        _selectedSensorTypeCode = appState.iotSensorTypes.first.code;
        _applySuggestedSerial(appState, _selectedSensorTypeCode, force: true);
      }
      if (appState.iotDevices.isNotEmpty) {
        _selectedDeviceId = appState.iotDevices.first.id;
      }
      if (appState.iotSensorTypes.isEmpty || appState.iotDevices.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await appState.refreshIoTData();
          if (!mounted) return;
          setState(() {
            _selectedSensorTypeCode ??= appState.iotSensorTypes.isNotEmpty
                ? appState.iotSensorTypes.first.code
                : null;
            _selectedDeviceId ??= appState.iotDevices.isNotEmpty
                ? appState.iotDevices.first.id
                : null;
            if (_serialCtrl.text.trim().isEmpty && _selectedSensorTypeCode != null) {
              _applySuggestedSerial(appState, _selectedSensorTypeCode, force: true);
            }
          });
        });
      }
    }
  }

  @override
  void dispose() {
    _serialCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _showQuickRegisterDeviceDialog(AppState appState) async {
    final isAr = appState.isArabic;
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String? dialogErr;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: appState.textDirection,
          child: AlertDialog(
            title: Text(
              isAr ? 'تسجيل وحدة ESP32 جديدة' : 'Register New ESP32 Board',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('esp32_code_input'),
                  controller: codeCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'رمز الوحدة (Device Code) *' : 'Device Code *',
                    hintText: 'ESP32-FARM-01',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('esp32_name_input'),
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'اسم الوحدة (اختياري)' : 'Board Name (optional)',
                  ),
                ),
                if (dialogErr != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    dialogErr!,
                    style: AppTextStyles.labelSm.copyWith(color: AppColors.error),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                key: const Key('esp32_save_button'),
                onPressed: saving
                    ? null
                    : () async {
                        final code = codeCtrl.text.trim();
                        if (code.isEmpty) {
                          setDialogState(() {
                            dialogErr = isAr
                                ? 'يرجى إدخال رمز وحدة ESP32.'
                                : 'Device code is required.';
                          });
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          dialogErr = null;
                        });
                        try {
                          final created = await appState.registerEsp32Device(
                            deviceCode: code,
                            deviceName: nameCtrl.text.trim(),
                          );
                          if (mounted) {
                            setState(() => _selectedDeviceId = created.id);
                          }
                          if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                        } on ApiException catch (e) {
                          setDialogState(() {
                            saving = false;
                            dialogErr = e.localizedMessage(isAr);
                          });
                        } catch (_) {
                          setDialogState(() {
                            saving = false;
                            dialogErr = isAr
                                ? 'تعذر تسجيل وحدة ESP32.'
                                : 'Failed to register ESP32 board.';
                          });
                        }
                      },
                child: Text(isAr ? 'تسجيل' : 'Register'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(AppState appState) async {
    final isAr = appState.isArabic;
    final serial = _serialCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[\s_]+'), '-');
    _serialCtrl.text = serial;
    if (_selectedFieldId == null) {
      setState(() {
        _errorMsg = isAr
            ? 'يجب اختيار الحقل الزراعي قبل تسجيل الحساس.'
            : 'A field must be selected before registering the sensor.';
      });
      return;
    }
    if (_selectedDeviceId == null) {
      setState(() {
        _errorMsg = isAr
            ? 'يرجى اختيار أو تسجيل وحدة ESP32 مرتبطة بالحساس.'
            : 'Please select or register an ESP32 controller.';
      });
      return;
    }
    if (_selectedSensorTypeCode == null || _selectedSensorTypeCode!.isEmpty) {
      setState(() {
        _errorMsg = isAr ? 'يرجى اختيار نوع الحساس.' : 'Please select a sensor type.';
      });
      return;
    }
    if (serial.isEmpty || !RegExp(r'^[A-Z0-9]+(-[A-Z0-9]+)*$').hasMatch(serial)) {
      setState(() {
        _errorMsg = isAr
            ? 'يرجى إدخال رقم تسلسلي صحيح (حروف إنجليزية كبيرة وأرقام وشرطة - فقط، مثل DHT22-001).'
            : 'Enter a valid serial number (uppercase letters, digits, and hyphens only, e.g. DHT22-001).';
      });
      return;
    }

    final matchedType = appState.iotSensorTypes.where(
      (t) => t.code == _selectedSensorTypeCode,
    );
    final unit = matchedType.isNotEmpty
        ? matchedType.first.defaultUnit
        : (_selectedSensorTypeCode == 'YL-69' ? 'ADC (0-4095)' : '°C / %');

    setState(() {
      _isSaving = true;
      _errorMsg = null;
    });

    try {
      await appState.registerFieldSensor(
        fieldId: _selectedFieldId!,
        deviceId: _selectedDeviceId!,
        serialNumber: serial,
        sensorType: _selectedSensorTypeCode!,
        unitOfMeasure: unit,
        description: _descCtrl.text.trim(),
        status: _selectedStatus,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم تسجيل الحساس وربطه بالحقل بنجاح (حالة الاتصال: غير متصل بعد).'
                  : 'Sensor registered and assigned to field (status: not connected yet).',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMsg = e.localizedMessage(isAr);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMsg = isAr
              ? 'تعذر حفظ الحساس. يرجى التحقق من الاتصال والمحاولة مجدداً.'
              : 'Failed to save sensor. Check connectivity and try again.';
        });
      }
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
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    FarmModel? selectedFarm;
    for (final f in appState.farms) {
      if (f.id == _selectedFarmId) {
        selectedFarm = f;
        break;
      }
    }
    final fieldsForFarm = selectedFarm?.fields ?? const <FieldModel>[];
    final validFieldIds = fieldsForFarm
        .map((f) => int.tryParse(f.id))
        .whereType<int>()
        .toSet();
    final validFieldValue =
        (_selectedFieldId != null && validFieldIds.contains(_selectedFieldId))
            ? _selectedFieldId
            : null;
    final validDeviceValue =
        appState.iotDevices.any((d) => d.id == _selectedDeviceId)
            ? _selectedDeviceId
            : null;
    final validTypeValue =
        appState.iotSensorTypes.any((t) => t.code == _selectedSensorTypeCode)
            ? _selectedSensorTypeCode
            : null;

    return Directionality(
      textDirection: appState.textDirection,
      child: Scaffold(
        key: const Key('register_sensor_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'تسجيل وربط حساس' : 'Register & Assign Sensor',
              subtitle: isAr
                  ? 'اختر الحقل ونوع الحساس ووحدة ESP32 المرتبطة به'
                  : 'Assign a physical sensor to a field and ESP32 controller',
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr ? 'المزرعة *' : 'Farm *',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    key: const Key('sensor_farm_dropdown'),
                    value: appState.farms.any((f) => f.id == _selectedFarmId)
                        ? _selectedFarmId
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      hintText: isAr ? 'اختر المزرعة' : 'Select farm',
                    ),
                    items: appState.farms
                        .map(
                          (f) => DropdownMenuItem<String>(
                            value: f.id,
                            child: Text(f.name),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedFarmId = val;
                        _selectedFieldId = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  Text(
                    isAr ? 'الحقل الزراعي *' : 'Field *',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (fieldsForFarm.isEmpty)
                    Text(
                      isAr
                          ? 'لا توجد حقول في المزرعة المختارة. أضف حقلاً من شاشة إدارة الحقول أولاً.'
                          : 'No fields in the selected farm. Create a field first.',
                      style: AppTextStyles.labelSm.copyWith(color: subColor),
                    )
                  else
                    DropdownButtonFormField<int>(
                      key: ValueKey('sensor_field_dropdown_$_selectedFarmId'),
                      value: validFieldValue,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: isAr ? 'اختر الحقل' : 'Select field',
                      ),
                      items: fieldsForFarm
                          .map((f) {
                            final fid = int.tryParse(f.id);
                            if (fid == null) return null;
                            return DropdownMenuItem<int>(
                              value: fid,
                              child: Text(f.name),
                            );
                          })
                          .whereType<DropdownMenuItem<int>>()
                          .toList(),
                      onChanged: (val) => setState(() => _selectedFieldId = val),
                    ),
                  const SizedBox(height: 12),

                  Text(
                    isAr ? 'نوع الحساس *' : 'Sensor Type *',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    key: const Key('sensor_type_dropdown'),
                    value: validTypeValue,
                    isExpanded: true,
                    decoration: InputDecoration(
                      hintText: isAr ? 'اختر نوع الحساس' : 'Select sensor type',
                    ),
                    items: appState.iotSensorTypes
                        .map(
                          (t) => DropdownMenuItem<String>(
                            value: t.code,
                            child: Text('${t.code} — ${t.localizedName(isAr)}'),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() {
                      _selectedSensorTypeCode = val;
                      _applySuggestedSerial(appState, val);
                    }),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'الرقم التسلسلي للحساس *' : 'Serial Number *',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(
                          () => _applySuggestedSerial(
                            appState,
                            _selectedSensorTypeCode,
                            force: true,
                          ),
                        ),
                        icon: const Icon(Icons.auto_fix_high, size: 15),
                        label: Text(isAr ? 'اقتراح تلقائي' : 'Auto-fill'),
                      ),
                    ],
                  ),
                  TextField(
                    key: const Key('sensor_serial_input'),
                    controller: _serialCtrl,
                    textDirection: TextDirection.ltr,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      TextInputFormatter.withFunction((oldVal, newVal) {
                        final normalized = newVal.text
                            .toUpperCase()
                            .replaceAll(RegExp(r'[\s_]+'), '-')
                            .replaceAll(RegExp(r'[^A-Z0-9-]'), '');
                        return TextEditingValue(
                          text: normalized,
                          selection: TextSelection.collapsed(
                            offset: normalized.length,
                          ),
                        );
                      }),
                    ],
                    onChanged: (_) => _serialManuallyEdited = true,
                    decoration: InputDecoration(
                      hintText: _suggestSerialNumber(
                        appState,
                        _selectedSensorTypeCode,
                      ),
                      helperText: isAr
                          ? 'يُنسّق تلقائياً: حروف كبيرة وشرطة (-) فقط — يطابق Firmware اللوحة.'
                          : 'Auto-formatted: uppercase & hyphens (-) only to match ESP32 firmware.',
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isAr ? 'وحدة التحكم ESP32 *' : 'ESP32 Controller *',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('quick_add_esp32_button'),
                        onPressed: () => _showQuickRegisterDeviceDialog(appState),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(isAr ? 'وحدة جديدة' : 'New Board'),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<int>(
                    key: const Key('sensor_device_dropdown'),
                    value: validDeviceValue,
                    isExpanded: true,
                    decoration: InputDecoration(
                      hintText: isAr
                          ? 'اختر وحدة ESP32'
                          : 'Select ESP32 controller',
                    ),
                    items: appState.iotDevices
                        .map(
                          (d) => DropdownMenuItem<int>(
                            value: d.id,
                            child: Text(
                              '${d.deviceCode} (${d.localizedConnectionState(isAr)})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _selectedDeviceId = val),
                  ),
                  const SizedBox(height: 12),

                  Text(
                    isAr ? 'حالة الحساس' : 'Sensor Status',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    key: const Key('sensor_status_dropdown'),
                    value: _selectedStatus,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(
                        value: 'active',
                        child: Text(isAr ? 'نشط' : 'Active'),
                      ),
                      DropdownMenuItem(
                        value: 'inactive',
                        child: Text(isAr ? 'غير نشط' : 'Inactive'),
                      ),
                      DropdownMenuItem(
                        value: 'maintenance',
                        child: Text(isAr ? 'قيد الصيانة' : 'Maintenance'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  Text(
                    isAr ? 'وصف اختياري' : 'Description (optional)',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _descCtrl,
                    decoration: InputDecoration(
                      hintText: isAr
                          ? 'مثال: حساس القطاع الشمالي'
                          : 'e.g. North terrace sensor',
                    ),
                  ),

                  if (_errorMsg != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('register_sensor_error'),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.errorSoftBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _errorMsg!,
                        style: AppTextStyles.bodySm.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    key: const Key('register_sensor_submit_button'),
                    onPressed: _isSaving ? null : () => _submit(appState),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving
                          ? (isAr ? 'جاري الحفظ...' : 'Saving...')
                          : (isAr ? 'حفظ وربط الحساس' : 'Save & Assign Sensor'),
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
