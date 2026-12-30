import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Dedicated Fields Management screen (`إدارة الحقول`) for a single [FarmModel].
///
/// Handles full CRUD for `fields` (`field_name`, `crop_type`, `area_value`,
/// `area_unit`, `notes`) and keeps the parent farm's total area consistent.
class FarmFieldsPage extends StatefulWidget {
  const FarmFieldsPage({super.key});

  @override
  State<FarmFieldsPage> createState() => _FarmFieldsPageState();
}

class _FarmFieldsPageState extends State<FarmFieldsPage> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final appState = AppStateScope.of(context);
        if (appState.currentUser != null && !appState.isSyncingData) {
          appState.refreshFarmMonitoring();
        }
      });
    }
  }

  List<String> get _cropOptions => [
    AppStrings.tr('بن يمني أصيل'),
    AppStrings.tr('بن يمني دوائري'),
    AppStrings.tr('بن يمني مطري'),
    AppStrings.tr('عديني'),
    AppStrings.tr('تفاحي'),
    AppStrings.tr('برعي'),
  ];

  Future<void> _showFieldFormSheet(
    BuildContext context,
    AppState appState, {
    required FarmModel farm,
    FieldModel? existingField,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final nameCtrl = TextEditingController(text: existingField?.name ?? '');
    final areaCtrl = TextEditingController(
      text: existingField?.areaValue != null
          ? existingField!.areaValue.toString()
          : '',
    );
    final cropCtrl = TextEditingController(
      text: existingField?.cropType ?? '',
    );
    final notesCtrl = TextEditingController(text: existingField?.notes ?? '');
    String selectedUnit = existingField?.areaUnit ?? 'hectare';
    bool isSaving = false;
    String? errorMsg;

    final units = [
      ('hectare', AppStrings.tr('هكتار')),
      ('m2', AppStrings.tr('م²')),
      ('acre', AppStrings.tr('فدان')),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Directionality(
              textDirection: AppStrings.of(context).textDirection,
              child: Padding(
                padding: EdgeInsets.only(
                  right: 20,
                  left: 20,
                  top: 18,
                  bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            existingField == null
                                ? AppStrings.tr('إضافة حقل جديد')
                                : AppStrings.tr('تعديل بيانات الحقل'),
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => Navigator.of(sheetCtx).pop(),
                            icon: Icon(Icons.close, color: subColor),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      Text(
                        AppStrings.tr('اسم الحقل *'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      TextField(
                        key: const Key('field_name_input'),
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('مثال: الحقل الشرقي'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.tr('نوع المحصول'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _cropOptions.map((crop) {
                          final sel = cropCtrl.text.trim() == crop;
                          return ChoiceChip(
                            label: Text(crop),
                            selected: sel,
                            selectedColor: AppColors.primaryContainer
                                .withValues(alpha: 0.16),
                            onSelected: (_) {
                              setSheetState(() {
                                cropCtrl.text = crop;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: cropCtrl,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('أو اكتب نوع المحصول يدوياً...'),
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('مساحة الحقل'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              key: const Key('field_area_input'),
                              controller: areaCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                hintText: AppStrings.tr('مثال: 1.5'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: Wrap(
                              spacing: 6,
                              children: units.map((u) {
                                final sel = selectedUnit == u.$1;
                                return ChoiceChip(
                                  label: Text(u.$2),
                                  selected: sel,
                                  onSelected: (_) {
                                    setSheetState(() => selectedUnit = u.$1);
                                  },
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('ملاحظات الحقل'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('field_notes_input'),
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('تفاصيل التربة أو شبكة الري...'),
                        ),
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            errorMsg!,
                            style: AppTextStyles.bodySm.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      ElevatedButton(
                        key: const Key('field_save_button'),
                        onPressed: isSaving
                            ? null
                            : () async {
                                final fieldName = nameCtrl.text.trim();
                                if (fieldName.isEmpty) {
                                  setSheetState(
                                    () => errorMsg = AppStrings.tr('يرجى إدخال اسم الحقل'),
                                  );
                                  return;
                                }
                                final rawArea = areaCtrl.text.trim();
                                final parsedArea = rawArea.isEmpty
                                    ? null
                                    : double.tryParse(rawArea);
                                if (rawArea.isNotEmpty &&
                                    (parsedArea == null || parsedArea <= 0)) {
                                  setSheetState(
                                    () => errorMsg =
                                        AppStrings.tr('يرجى إدخال مساحة صحيحة أكبر من صفر'),
                                  );
                                  return;
                                }
                                setSheetState(() {
                                  isSaving = true;
                                  errorMsg = null;
                                });
                                try {
                                  if (existingField == null) {
                                    await appState.addFieldToFarm(
                                      farmId: farm.id,
                                      fieldName: fieldName,
                                      areaValue: parsedArea,
                                      areaUnit: selectedUnit,
                                      cropType: cropCtrl.text.trim(),
                                      notes: notesCtrl.text.trim(),
                                    );
                                  } else {
                                    await appState.updateFieldInFarm(
                                      farmId: farm.id,
                                      fieldId: existingField.id,
                                      fieldName: fieldName,
                                      areaValue: parsedArea,
                                      areaUnit: selectedUnit,
                                      cropType: cropCtrl.text.trim(),
                                      notes: notesCtrl.text.trim(),
                                    );
                                  }
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                } on ApiException catch (e) {
                                  setSheetState(() {
                                    isSaving = false;
                                    errorMsg = e.userMessageAr;
                                  });
                                } catch (_) {
                                  setSheetState(() {
                                    isSaving = false;
                                    errorMsg =
                                        AppStrings.tr('تعذر حفظ بيانات الحقل. يرجى المحاولة مرة أخرى.');
                                  });
                                }
                              },
                        child: Text(
                          isSaving
                              ? AppStrings.tr('جاري الحفظ...')
                              : (existingField == null
                                    ? AppStrings.tr('إضافة الحقل')
                                    : AppStrings.tr('حفظ التعديلات')),
                        ),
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

  Future<void> _confirmDeleteField(
    BuildContext context,
    AppState appState, {
    required FarmModel farm,
    required FieldModel field,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => Directionality(
        textDirection: AppStrings.of(context).textDirection,
        child: AlertDialog(
          title: Text(AppStrings.tr('حذف الحقل')),
          content: Text(AppStrings.tr('هل تريد حذف "${field.name}" من "${farm.name}"؟')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(AppStrings.tr('إلغاء')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(AppStrings.tr('حذف')),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await appState.deleteFieldFromFarm(farmId: farm.id, fieldId: field.id);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessageAr)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.tr('تعذر حذف الحقل (قد يكون مرتبطاً بحساسات نشطة).')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final routeArg = ModalRoute.of(context)?.settings.arguments;
    final farmId = routeArg is String ? routeArg : null;
    final farm = appState.farms.isEmpty
        ? null
        : appState.farms.firstWhere(
            (f) => f.id == farmId,
            orElse: () => appState.farms[appState.selectedFarmIndex],
          );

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

    if (farm == null) {
      return Directionality(
        textDirection: AppStrings.of(context).textDirection,
        child: Scaffold(
          backgroundColor: bgColor,
          bottomNavigationBar: const AgriTechBottomNav(
            currentTab: AgriTechNavTab.farms,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgriTechInternalHeader(
                title: AppStrings.tr('إدارة الحقول'),
                subtitle: AppStrings.tr('لا توجد مزرعة محددة'),
                showBackButton: true,
              ),
              AgriTechWhiteSheetContainer(
                padding: EdgeInsets.all(24),
                child: Center(child: Text(AppStrings.tr('يرجى إضافة مزرعة أولاً.'))),
              ),
            ],
          ),
        ),
      );
    }

    final areaStr = farm.areaHectares == farm.areaHectares.truncateToDouble()
        ? farm.areaHectares.toInt().toString()
        : farm.areaHectares.toStringAsFixed(2);

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        key: const Key('farm_fields_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.farms,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('حقول ${farm.name}'),
              subtitle: AppStrings.tr('${farm.location} • إجمالي المساحة $areaStr هكتار'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Summary Bar
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.tr('عدد الحقول'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${farm.fields.length}',
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 34, color: borderColor),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.tr('المساحة الإجمالية للمزرعة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppStrings.tr('$areaStr هكتار'),
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  ElevatedButton.icon(
                    key: const Key('add_field_button'),
                    onPressed: () =>
                        _showFieldFormSheet(context, appState, farm: farm),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    label: Text(AppStrings.tr('إضافة حقل جديد')),
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pushNamed(AppRoutes.fieldSensors),
                          icon: const Icon(Icons.sensors, size: 18),
                          label: Text(AppStrings.tr('إدارة الحساسات')),
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pushNamed(AppRoutes.esp32Connect),
                          icon: const Icon(Icons.bluetooth_connected, size: 18),
                          label: Text(AppStrings.tr('ربط ESP32')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (farm.fields.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.grid_view_rounded,
                            size: 46,
                            color: subColor,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppStrings.tr('لا توجد حقول مضافة لهذه المزرعة بعد.'),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final field in farm.fields) ...[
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
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    field.name,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.badgeSoftGreen,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    AppStrings.tr(field.areaDisplayLabel),
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (field.cropType.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.eco_outlined,
                                    size: 16,
                                    color: AppColors.primaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppStrings.tr('المحصول: ${field.cropType}'),
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (field.notes.isNotEmpty) ...[
                              SizedBox(height: 6),
                              Text(
                                field.notes,
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ],
                            Builder(
                              builder: (context) {
                                final isAr = AppStrings.of(context).isAr;
                                final fieldIdInt = int.tryParse(field.id);
                                final fieldSensors = fieldIdInt == null
                                    ? const []
                                    : appState.iotSensors
                                        .where((s) => s.fieldId == fieldIdInt)
                                        .toList();
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 10),
                                    Text(
                                      AppStrings.tr('الحساسات المرتبطة بالحقل (${fieldSensors.length})'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    if (fieldSensors.isEmpty)
                                      Text(
                                        AppStrings.tr('لا توجد حساسات مرتبطة بهذا الحقل بعد.'),
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: subColor,
                                        ),
                                      )
                                    else
                                      for (final s in fieldSensors) ...[
                                        Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.onSurface
                                                : AppColors.surfaceContainerLow,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: borderColor),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                s.isDht22
                                                    ? Icons.device_thermostat
                                                    : (s.isYl69
                                                          ? Icons.water_drop_outlined
                                                          : Icons.sensors),
                                                size: 16,
                                                color: AppColors.primaryContainer,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${s.displayName(isAr)} (${s.serialNumber})',
                                                      style: AppTextStyles.labelSm.copyWith(
                                                        color: textColor,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                                    Text(
                                                      s.latestReading != null
                                                          ? AppStrings.tr('آخر قراءة: ${s.latestReading!.formattedSummary(isAr)}')
                                                          : AppStrings.tr('لا توجد قراءة بعد'),
                                                      style: AppTextStyles.labelSm.copyWith(
                                                        color: s.latestReading != null
                                                            ? AppColors.primary
                                                            : subColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: s.isConnected
                                                      ? AppColors.badgeSoftGreen
                                                      : const Color(0xFFFEF3C7),
                                                  borderRadius: BorderRadius.circular(99),
                                                ),
                                                child: Text(
                                                  s.localizedConnectionState(isAr),
                                                  style: AppTextStyles.labelSm.copyWith(
                                                    color: s.isConnected
                                                        ? AppColors.primaryContainer
                                                        : const Color(0xFFB45309),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                  ],
                                );
                              },
                            ),
                            const Divider(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _showFieldFormSheet(
                                    context,
                                    appState,
                                    farm: farm,
                                    existingField: field,
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: Text(AppStrings.tr('تعديل')),
                                ),
                                SizedBox(width: 8),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  onPressed: () => _confirmDeleteField(
                                    context,
                                    appState,
                                    farm: farm,
                                    field: field,
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                  ),
                                  label: Text(AppStrings.tr('حذف')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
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
