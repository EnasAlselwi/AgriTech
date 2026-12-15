import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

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
    final notesCtrl = TextEditingController(text: existingField?.notes ?? '');
    String selectedFarmId = existingField?.farmId ?? farm.id;
    String selectedUnit = existingField?.areaUnit ?? 'hectare';

    int? selectedCropId = existingField?.cropId;
    int? selectedVarietyId = existingField?.varietyId;
    if (selectedCropId == null && existingField != null && existingField.cropType.isNotEmpty) {
      final matchedVar = appState.referenceCatalog
          .findVarietyByNameOrCode(existingField.cropType);
      if (matchedVar != null) {
        selectedCropId = matchedVar.cropId;
        selectedVarietyId = matchedVar.id;
      } else {
        selectedCropId = appState.referenceCatalog
            .findCropByNameOrCode(existingField.cropType)
            ?.id;
      }
    }
    if (selectedCropId == null &&
        existingField == null &&
        appState.referenceCatalog.crops.length == 1) {
      selectedCropId = appState.referenceCatalog.crops.first.id;
    }
    if (selectedCropId != null && selectedVarietyId != null) {
      final allowedVars = appState.referenceCatalog
          .varietiesForCropId(selectedCropId);
      if (!allowedVars.any((v) => v.id == selectedVarietyId)) {
        selectedVarietyId = null;
      }
    }

    bool isSaving = false;
    String? errorMsg;

    final units = const [
      ('hectare', 'هكتار'),
      ('m2', 'م²'),
      ('acre', 'فدان'),
    ];

    if (appState.referenceCatalog.isEmpty && !appState.isLoadingReferenceData) {
      appState.loadReferenceData();
    }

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
            final isAr = appState.isArabic;
            final dbCrops = appState.referenceCatalog.crops;
            final validCropValue = dbCrops.any((c) => c.id == selectedCropId)
                ? selectedCropId
                : null;
            final dbVarieties = appState.referenceCatalog
                .varietiesForCropId(validCropValue);
            final validVarietyValue =
                dbVarieties.any((v) => v.id == selectedVarietyId)
                    ? selectedVarietyId
                    : null;
            return Directionality(
              textDirection: appState.textDirection,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: 20,
                  end: 20,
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
                                ? AppStrings.of(context).tr('إضافة حقل جديد')
                                : AppStrings.of(context).tr('تعديل بيانات الحقل'),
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
                      if (existingField == null && appState.farms.length > 1) ...[
                        Text(
                          isAr ? 'المزرعة *' : 'Farm *',
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          key: const Key('field_farm_dropdown'),
                          value: appState.farms.any(
                                (f) => f.id == selectedFarmId,
                              )
                              ? selectedFarmId
                              : farm.id,
                          isExpanded: true,
                          items: appState.farms
                              .map(
                                (f) => DropdownMenuItem<String>(
                                  value: f.id,
                                  child: Text(f.name),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setSheetState(() => selectedFarmId = val);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(AppStrings.of(context).tr('اسم الحقل *'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('field_name_input'),
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context).tr('مثال: الحقل الشرقي'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isAr ? 'المحصول' : 'Crop',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (appState.isLoadingReferenceData && dbCrops.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(minHeight: 3),
                        )
                      else if (dbCrops.isEmpty)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'لا توجد محاصيل محملة من الخادم حالياً.'
                                    : 'No crops loaded from server yet.',
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                await appState.loadReferenceData(
                                  forceRefresh: true,
                                );
                                setSheetState(() {});
                              },
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        )
                      else
                        DropdownButtonFormField<int?>(
                          key: const Key('field_crop_dropdown'),
                          value: validCropValue,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: isAr ? 'اختر المحصول' : 'Select crop',
                          ),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(
                                isAr ? 'غير محدد' : 'Not specified',
                              ),
                            ),
                            ...dbCrops.map(
                              (crop) => DropdownMenuItem<int?>(
                                value: crop.id,
                                child: Text(crop.localizedName(isAr)),
                              ),
                            ),
                          ],
                          onChanged: (newCropId) {
                            setSheetState(() {
                              if (selectedCropId != newCropId) {
                                selectedCropId = newCropId;
                                // Clear incompatible variety whenever crop changes
                                final allowed = appState.referenceCatalog
                                    .varietiesForCropId(newCropId);
                                if (!allowed.any(
                                  (v) => v.id == selectedVarietyId,
                                )) {
                                  selectedVarietyId = null;
                                }
                              }
                            });
                          },
                        ),
                      const SizedBox(height: 12),
                      Text(
                        isAr ? 'الصنف (اختياري)' : 'Crop Variety (Optional)',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (validCropValue == null)
                        Text(
                          isAr
                              ? 'اختر المحصول أولاً لعرض الأصناف المرتبطة به.'
                              : 'Select a crop first to view its varieties.',
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
                          ),
                        )
                      else if (dbVarieties.isEmpty)
                        Text(
                          isAr
                              ? 'لا توجد أصناف مسجلة لهذا المحصول — يمكنك الحفظ بدون اختيار صنف.'
                              : 'No varieties registered for this crop — you may save without a variety.',
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
                          ),
                        )
                      else
                        DropdownButtonFormField<int?>(
                          key: ValueKey('field_variety_dropdown_$validCropValue'),
                          value: validVarietyValue,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: isAr
                                ? 'اختر الصنف (اختياري)'
                                : 'Select variety (optional)',
                          ),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(
                                isAr ? 'بدون صنف محدد' : 'No specific variety',
                              ),
                            ),
                            ...dbVarieties.map(
                              (variety) => DropdownMenuItem<int?>(
                                value: variety.id,
                                child: Text(variety.localizedName(isAr)),
                              ),
                            ),
                          ],
                          onChanged: (newVarId) {
                            setSheetState(() {
                              selectedVarietyId = newVarId;
                            });
                          },
                        ),
                      if (existingField != null &&
                          validCropValue == null &&
                          existingField.cropType.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          isAr
                              ? 'المحصول المسجل سابقاً: ${existingField.cropType}'
                              : 'Previously saved crop: ${existingField.cropType}',
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('مساحة الحقل'),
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
                                hintText: AppStrings.of(context).tr('مثال: 1.5'),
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
                                  label: Text(AppStrings.of(context).tr(u.$2)),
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
                      const SizedBox(height: 12),
                      Text(AppStrings.of(context).tr('ملاحظات الحقل'),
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
                          hintText: AppStrings.of(context).tr('تفاصيل التربة أو شبكة الري...'),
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
                                    () => errorMsg = AppStrings.of(context).tr('يرجى إدخال اسم الحقل'),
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
                                        AppStrings.of(context).tr('يرجى إدخال مساحة صحيحة أكبر من صفر'),
                                  );
                                  return;
                                }
                                setSheetState(() {
                                  isSaving = true;
                                  errorMsg = null;
                                });
                                try {
                                  final chosenCrop = appState.referenceCatalog
                                      .findCropById(selectedCropId);
                                  final chosenVariety = appState.referenceCatalog
                                      .findVarietyById(selectedVarietyId);
                                  final safeVarietyId = (chosenCrop != null &&
                                          chosenVariety != null &&
                                          chosenVariety.cropId == chosenCrop.id)
                                      ? chosenVariety.id
                                      : null;
                                  final resolvedCropType =
                                      chosenVariety?.nameAr ??
                                      chosenCrop?.nameAr ??
                                      existingField?.cropType ??
                                      '';
                                  if (existingField == null) {
                                    await appState.addFieldToFarm(
                                      farmId: selectedFarmId,
                                      fieldName: fieldName,
                                      areaValue: parsedArea,
                                      areaUnit: selectedUnit,
                                      cropId: chosenCrop?.id,
                                      varietyId: safeVarietyId,
                                      cropType: resolvedCropType,
                                      notes: notesCtrl.text.trim(),
                                    );
                                  } else {
                                    await appState.updateFieldInFarm(
                                      farmId: farm.id,
                                      fieldId: existingField.id,
                                      fieldName: fieldName,
                                      areaValue: parsedArea,
                                      areaUnit: selectedUnit,
                                      cropId: chosenCrop?.id,
                                      varietyId: safeVarietyId,
                                      cropType: resolvedCropType,
                                      notes: notesCtrl.text.trim(),
                                    );
                                  }
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                } on ApiException catch (e) {
                                  setSheetState(() {
                                    isSaving = false;
                                    errorMsg = e.localizedMessage(isAr);
                                  });
                                } catch (_) {
                                  setSheetState(() {
                                    isSaving = false;
                                    errorMsg =
                                        AppStrings.of(context).tr('تعذر حفظ بيانات الحقل. يرجى المحاولة مرة أخرى.');
                                  });
                                }
                              },
                        child: Text(
                          AppStrings.of(context).tr(
                            isSaving
                                ? 'جاري الحفظ...'
                                : (existingField == null
                                      ? 'إضافة الحقل'
                                      : 'حفظ التعديلات'),
                          ),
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
        textDirection: Directionality.of(context),
        child: AlertDialog(
          title: Text(AppStrings.of(context).tr('حذف الحقل')),
          content: Text('هل تريد حذف "${field.name}" من "${farm.name}"؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(AppStrings.of(context).tr('إلغاء')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(AppStrings.of(context).tr('حذف')),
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
            content: Text(AppStrings.of(context).tr('تعذر حذف الحقل (قد يكون مرتبطاً بحساسات نشطة).')),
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
        textDirection: Directionality.of(context),
        child: Scaffold(
          backgroundColor: bgColor,
          bottomNavigationBar: const AgriTechBottomNav(
            currentTab: AgriTechNavTab.farms,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgriTechInternalHeader(
                title: AppStrings.of(context).tr('إدارة الحقول'),
                subtitle: AppStrings.of(context).tr('لا توجد مزرعة محددة'),
                showBackButton: true,
              ),
              AgriTechWhiteSheetContainer(
                padding: EdgeInsets.all(24),
                child: Center(child: Text(AppStrings.of(context).tr('يرجى إضافة مزرعة أولاً.'))),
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
      textDirection: Directionality.of(context),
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
              title: AppStrings.of(context).tr('حقول ${farm.name}'),
              subtitle: AppStrings.of(context).tr('${farm.location} • إجمالي المساحة $areaStr هكتار'),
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
                              Text(AppStrings.of(context).tr('عدد الحقول'),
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
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(AppStrings.of(context).tr('المساحة الإجمالية للمزرعة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(AppStrings.of(context).tr('$areaStr هكتار'),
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
                    label: Text(AppStrings.of(context).tr('إضافة حقل جديد')),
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
                          Text(AppStrings.of(context).tr('لا توجد حقول مضافة لهذه المزرعة بعد.'),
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
                                    field.areaDisplayLabel,
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (field
                                .localizedCropLabel(
                                  appState.isArabic,
                                  catalog: appState.referenceCatalog,
                                )
                                .isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.eco_outlined,
                                    size: 16,
                                    color: AppColors.primaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${appState.isArabic ? 'المحصول' : 'Crop'}: ${field.localizedCropLabel(appState.isArabic, catalog: appState.referenceCatalog)}',
                                      style: AppTextStyles.bodySm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (field.notes.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                field.notes,
                                style: AppTextStyles.bodySm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ],
                            const Divider(height: 18),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 4,
                              children: [
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context)
                                      .pushNamed(AppRoutes.fieldSensors),
                                  icon: const Icon(
                                    Icons.sensors,
                                    size: 18,
                                  ),
                                  label: Text(
                                    appState.isArabic
                                        ? 'الحساسات'
                                        : 'Sensors',
                                  ),
                                ),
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
                                  label: Text(AppStrings.of(context).tr('تعديل')),
                                ),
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
                                  label: Text(AppStrings.of(context).tr('حذف')),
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
