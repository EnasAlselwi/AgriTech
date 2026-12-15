import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 12: Devices and Sensors Management (`إدارة الأجهزة والحساسات`).
/// Faithful implementation of `design_reference/stitch_agritech_admin/.../agritech_2/code.html`.
class AdminDevicesPage extends StatefulWidget {
  const AdminDevicesPage({super.key});

  @override
  State<AdminDevicesPage> createState() => _AdminDevicesPageState();
}

class _AdminDevicesPageState extends State<AdminDevicesPage> {
  int _selectedSegment = 0; // 0: الأجهزة (All), 1: الحساسات (Sensors only)
  String _statusFilter =
      'all'; // 'all' | 'connected' | 'disconnected' | 'maintenance'
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddDeviceModal(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController(
      text: '#DV0${30 + appState.adminDevices.length}',
    );
    String selectedTypeLabel = 'وحدة تحكم رئيسية (Gateway/ESP32)';
    String selectedFarm = 'مزرعة الجبل الأخضر';
    String? errorMessage;

    final typeOptions = const [
      ('device', 'وحدة تحكم رئيسية (Gateway/ESP32)'),
      ('sensor', 'مستشعر رطوبة التربة (Soil Sensor)'),
      ('sensor', 'مستشعر حرارة ومناخ (Climate DHT)'),
      ('device', 'محطة تجميع بيانات متعددة'),
    ];
    final farms = const [
      'مزرعة الجبل الأخضر',
      'مزرعة الوادي',
      'مزرعة السرة',
      'مزرعة الروابي',
      'مزرعة النور',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Directionality(
              textDirection: Directionality.of(context),
              child: Padding(
                key: const Key('admin_add_device_modal'),
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.badgeSoftGreen,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.add,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    AppStrings.of(context).tr('تسجيل جهاز أو حساس جديد'),
                                    style: AppTextStyles.headlineSm.copyWith(
                                      color: textColor,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Text(AppStrings.of(context).tr('اسم الجهاز / المستشعر'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_add_device_name_field'),
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('مثال: محطة مراقبة الطقس 3'),
                          errorText: errorMessage,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('نوع الجهاز'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: selectedTypeLabel,
                        items: typeOptions
                            .map(
                              (opt) => DropdownMenuItem<String>(
                                value: opt.$2,
                                child: Text(
                                  opt.$2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedTypeLabel = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('الربط بالمزرعة'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: selectedFarm,
                        items: farms
                            .map(
                              (f) => DropdownMenuItem<String>(
                                value: f,
                                child: Text(
                                  f,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedFarm = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('الرقم التعريفي الفريد (MAC / Serial ID)'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          key: const Key('admin_add_device_code_field'),
                          controller: codeCtrl,
                          decoration: const InputDecoration(hintText: '#DV030'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_device_button'),
                              onPressed: () {
                                final title = nameCtrl.text.trim();
                                if (title.isEmpty) {
                                  setSheetState(() {
                                    errorMessage =
                                        'يرجى إدخال اسم الجهاز أو الحساس';
                                  });
                                  return;
                                }
                                final matchedOption = typeOptions.firstWhere(
                                  (e) => e.$2 == selectedTypeLabel,
                                  orElse: () => typeOptions.first,
                                );
                                appState.addAdminDevice(
                                  id: codeCtrl.text.trim().isEmpty
                                      ? '#DV030'
                                      : codeCtrl.text.trim(),
                                  title: title,
                                  technicalDescription: matchedOption.$2,
                                  deviceType: matchedOption.$1,
                                  farmName: selectedFarm,
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'تم تسجيل "$title" وربطه بـ $selectedFarm بنجاح',
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.of(context).tr('حفظ الجهاز')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: Text(AppStrings.of(context).tr('إلغاء')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDeviceDetailsBottomSheet(
    BuildContext context,
    AdminDeviceItemModel device,
  ) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: Directionality.of(context),
          child: Padding(
            key: const Key('admin_device_details_sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.outlineVariant,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DeviceStatusBadge(status: device.status),
                          const SizedBox(height: 6),
                          Text(
                            device.title,
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const Divider(height: 20),
                _DetailRow(
                  label: AppStrings.of(context).tr('الوصف التقني:'),
                  value: device.technicalDescription,
                  textColor: textColor,
                  subColor: subColor,
                ),
                const Divider(height: 16),
                _DetailRow(
                  label: AppStrings.of(context).tr('المعرف البرمجي:'),
                  value: device.id,
                  valueColor: AppColors.primary,
                  textColor: textColor,
                  subColor: subColor,
                  isLtr: true,
                ),
                const Divider(height: 16),
                _DetailRow(
                  label: AppStrings.of(context).tr('المزرعة الملحقة:'),
                  value: device.farmName,
                  textColor: textColor,
                  subColor: subColor,
                ),
                const Divider(height: 16),
                _DetailRow(
                  label: AppStrings.of(context).tr('تاريخ آخر تزامن:'),
                  value: device.lastSyncDate,
                  textColor: textColor,
                  subColor: subColor,
                  isLtr: true,
                ),
                const Divider(height: 16),
                _DetailRow(
                  label: AppStrings.of(context).tr('مستوى البطارية / الطاقة:'),
                  value: '${device.batteryPercent}%',
                  valueColor: const Color(0xFF16A34A),
                  textColor: textColor,
                  subColor: subColor,
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          appState.updateAdminDeviceStatus(
                            device.id,
                            'connected',
                          );
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.of(context).tr('تم إرسال إشارة إعادة تشغيل للجهاز ${device.id} وتحديث الاتصال'),
                              ),
                            ),
                          );
                        },
                        child: Text(AppStrings.of(context).tr('إعادة تشغيل الجهاز')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.of(context).tr('تم تفعيل وضع المعايرة والفحص الفني للجهاز ${device.title}'),
                              ),
                            ),
                          );
                        },
                        child: Text(AppStrings.of(context).tr('معايرة القياسات')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    final query = _searchCtrl.text.trim().toLowerCase();
    final filteredDevices = appState.adminDevices.where((d) {
      if (_selectedSegment == 1 && d.deviceType != 'sensor') {
        return false;
      }
      if (_statusFilter != 'all' && d.status != _statusFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        return d.id.toLowerCase().contains(query) ||
            d.title.toLowerCase().contains(query) ||
            d.farmName.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    final totalDevices = appState.adminDevices.length;
    final connectedDevices = appState.adminDevices
        .where((d) => d.status == 'connected')
        .length;
    final offlineDevices = appState.adminDevices
        .where((d) => d.status == 'offline')
        .length;
    final maintenanceDevices = appState.adminDevices
        .where((d) => d.status == 'maintenance')
        .length;

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.devices,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.of(context).tr('إدارة الأجهزة والحساسات'),
              subtitle: AppStrings.of(context).tr('متابعة الأجهزة المسجلة والحساسات وربطها بالمزارع.'),
              replaceSettingsWithBackWhenCanPop: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Device Summary Card (`ملخص الأجهزة`)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.of(context).tr('ملخص الأجهزة'),
                                style: AppTextStyles.headlineSm.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _DeviceMetricCol(
                                  icon: Icons.memory_outlined,
                                  iconColor: AppColors.primary,
                                  value: '$totalDevices',
                                  valueColor: AppColors.primary,
                                  label: AppStrings.of(context).tr('إجمالي الأجهزة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _DeviceMetricCol(
                                  icon: Icons.wifi,
                                  iconColor: const Color(0xFF059669),
                                  value: '$connectedDevices',
                                  valueColor: AppColors.primary,
                                  label: AppStrings.of(context).tr('متصلة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _DeviceMetricCol(
                                  icon: Icons.wifi_off_outlined,
                                  iconColor: const Color(0xFFD97706),
                                  value: '$offlineDevices',
                                  valueColor: const Color(0xFFD97706),
                                  label: AppStrings.of(context).tr('غير متصلة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _DeviceMetricCol(
                                  icon: Icons.warning_amber_rounded,
                                  iconColor: const Color(0xFFDC2626),
                                  value: '$maintenanceDevices',
                                  valueColor: const Color(0xFFDC2626),
                                  label: AppStrings.of(context).tr('بحاجة لصيانة'),
                                  subColor: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. Add New Device Button (`إضافة جهاز جديد`)
                  InkWell(
                    key: const Key('admin_open_add_device_modal_btn'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showAddDeviceModal(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Icon(
                            Icons.add_box_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppStrings.of(context).tr('إضافة جهاز جديد'),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.labelLg.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Tabs Segmented Control (`الأجهزة` | `الحساسات`)
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            key: const Key('admin_devices_tab_all'),
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => setState(() => _selectedSegment = 0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedSegment == 0
                                    ? AppColors.primaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.memory_outlined,
                                    size: 18,
                                    color: _selectedSegment == 0
                                        ? Colors.white
                                        : AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      AppStrings.of(context).tr('الأجهزة'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        color: _selectedSegment == 0
                                            ? Colors.white
                                            : textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            key: const Key('admin_devices_tab_sensors'),
                            borderRadius: BorderRadius.circular(99),
                            onTap: () => setState(() => _selectedSegment = 1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedSegment == 1
                                    ? AppColors.primaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.sensors,
                                    size: 18,
                                    color: _selectedSegment == 1
                                        ? Colors.white
                                        : AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      AppStrings.of(context).tr('الحساسات'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        color: _selectedSegment == 1
                                            ? Colors.white
                                            : textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 4. Search and Filters Bar
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('admin_devices_search_field'),
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: AppStrings.of(context).tr('ابحث برقم الجهاز أو اسمه أو اسم المزرعة...'),
                            prefixIcon: Icon(Icons.search, size: 18),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      PopupMenuButton<String>(
                        key: const Key('admin_devices_filter_button'),
                        onSelected: (val) =>
                            setState(() => _statusFilter = val),
                        itemBuilder: (context) => [
                          PopupMenuItem(value: 'all', child: Text(AppStrings.of(context).tr('الكل'))),
                          PopupMenuItem(
                            value: 'connected',
                            child: Text(AppStrings.of(context).tr('متصل فقط')),
                          ),
                          PopupMenuItem(
                            value: 'disconnected',
                            child: Text(AppStrings.of(context).tr('غير متصل')),
                          ),
                          PopupMenuItem(
                            value: 'maintenance',
                            child: Text(AppStrings.of(context).tr('بحاجة لصيانة')),
                          ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.onSurface
                                : AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.filter_alt_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(AppStrings.of(context).tr('تصفية'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 5. Device Cards List
                  if (filteredDevices.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(AppStrings.of(context).tr('لا توجد أجهزة مطابقة لبحثك الحالي.'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd.copyWith(color: subColor),
                      ),
                    )
                  else
                    ...filteredDevices.map(
                      (device) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AdminDeviceCard(
                          device: device,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textColor: textColor,
                          subColor: subColor,
                          onCopyId: () {
                            Clipboard.setData(ClipboardData(text: device.id));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context).tr('تم نسخ المعرف ${device.id} بنجاح'),
                                ),
                              ),
                            );
                          },
                          onViewDetails: () =>
                              _showDeviceDetailsBottomSheet(context, device),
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

class _DeviceMetricCol extends StatelessWidget {
  const _DeviceMetricCol({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.valueColor,
    required this.label,
    required this.subColor,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final Color valueColor;
  final String label;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: iconColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10.5,
            color: subColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _DeviceStatusBadge extends StatelessWidget {
  const _DeviceStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final String label;
    final IconData icon;

    switch (status) {
      case 'connected':
        bg = const Color(0xFFE8F6E8);
        fg = const Color(0xFF227113);
        label = 'متصل';
        icon = Icons.check_circle;
      case 'disconnected':
        bg = const Color(0xFFFFF4E5);
        fg = const Color(0xFFD97706);
        label = 'غير متصل';
        icon = Icons.wifi_off_outlined;
      case 'maintenance':
      default:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFDC2626);
        label = 'بحاجة لصيانة';
        icon = Icons.build_outlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            AppStrings.of(context).tr(label),
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 10,
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminDeviceCard extends StatelessWidget {
  const _AdminDeviceCard({
    required this.device,
    required this.cardBg,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
    required this.onCopyId,
    required this.onViewDetails,
  });

  final AdminDeviceItemModel device;
  final Color cardBg;
  final Color borderColor;
  final Color textColor;
  final Color subColor;
  final VoidCallback onCopyId;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final idCopyButton = InkWell(
      onTap: onCopyId,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.copy_outlined,
            size: 12,
            color: AppColors.primary,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                device.id,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSm.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final detailsButton = InkWell(
      key: Key('admin_device_details_btn_${device.id}'),
      onTap: onViewDetails,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                AppStrings.of(context).tr('عرض التفاصيل'),
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSm.copyWith(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right,
              size: 13,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 430) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        device.imageAsset,
                        width: 54,
                        height: 54,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.memory_outlined,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  device.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            device.technicalDescription,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSm.copyWith(
                              fontSize: 10.5,
                              color: subColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _DeviceStatusBadge(status: device.status),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          idCopyButton,
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 12,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  device.farmName,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.labelSm.copyWith(
                                    fontSize: 10,
                                    color: subColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              device.lastSyncDate,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSm.copyWith(
                                fontSize: 10,
                                color: subColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(child: detailsButton),
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              // Right column (in RTL): Thumbnail + Name & Tech Description
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  device.imageAsset,
                  width: 54,
                  height: 54,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.memory_outlined,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            device.title,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      device.technicalDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm.copyWith(
                        fontSize: 10.5,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Middle column: Code, Farm, Date
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    idCopyButton,
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            device.farmName,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelSm.copyWith(
                              fontSize: 10,
                              color: subColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        device.lastSyncDate,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSm.copyWith(
                          fontSize: 10,
                          color: subColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Left column (in RTL): Status Badge + View Details Button
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _DeviceStatusBadge(status: device.status),
                  const SizedBox(height: 8),
                  detailsButton,
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.valueColor,
    this.isLtr = false,
  });

  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final Color? valueColor;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(AppStrings.of(context).tr(label), style: AppTextStyles.bodySm.copyWith(color: subColor)),
        const SizedBox(width: 12),
        Flexible(
          child: isLtr
              ? Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    value,
                    style: AppTextStyles.labelMd.copyWith(
                      color: valueColor ?? textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : Text(
                  value,
                  textAlign: TextAlign.end,
                  style: AppTextStyles.labelMd.copyWith(
                    color: valueColor ?? textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ],
    );
  }
}
