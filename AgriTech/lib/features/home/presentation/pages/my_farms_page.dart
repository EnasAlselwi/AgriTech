import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../shared/widgets/yemen_location_picker.dart';

/// Screen 11 (`agritech_12` — My Farms / `مزارعي`).
/// Reproduces `design_reference/stitch_agritech_mobile_auth_redesign/agritech_12/screen.png`
/// and `code.html`.
class MyFarmsPage extends StatefulWidget {
  const MyFarmsPage({super.key});

  @override
  State<MyFarmsPage> createState() => _MyFarmsPageState();
}

class _MyFarmsPageState extends State<MyFarmsPage> {
  String _sortBy = 'المساحة'; // 'المساحة', 'الموقع', 'عدد الحساسات'

  List<FarmModel> _sortedFarms(List<FarmModel> rawFarms) {
    final copy = List<FarmModel>.from(rawFarms);
    if (_sortBy == 'المساحة') {
      copy.sort((a, b) => b.areaHectares.compareTo(a.areaHectares));
    } else if (_sortBy == 'الموقع') {
      copy.sort((a, b) => a.location.compareTo(b.location));
    } else if (_sortBy == 'عدد الحساسات') {
      copy.sort((a, b) => b.connectedSensors.compareTo(a.connectedSensors));
    }
    return copy;
  }

  Future<void> _showSortSheet(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final options = [
      ('المساحة', 'من الأكبر إلى الأصغر مساحة (بالهكتار)', Icons.square_foot),
      ('الموقع', 'ترتيب أبجدي حسب منطقة المزرعة', Icons.location_on_outlined),
      ('عدد الحساسات', 'من الأكثر حساسات متصلة إلى الأقل', Icons.sensors),
    ];

    await showModalBottomSheet<void>(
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.sort,
                          color: AppColors.primaryContainer,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppStrings.tr('ترتيب المزارع حسب'),
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: Icon(Icons.close, color: subColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final opt in options) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _sortBy = opt.$1;
                      });
                      Navigator.of(sheetContext).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _sortBy == opt.$1
                            ? AppColors.primaryContainer.withValues(alpha: 0.1)
                            : (isDark
                                  ? AppColors.onSurface
                                  : AppColors.surfaceContainerLow),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _sortBy == opt.$1
                              ? AppColors.primaryContainer
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            opt.$3,
                            color: _sortBy == opt.$1
                                ? AppColors.primaryContainer
                                : subColor,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr(opt.$1),
                                  style: AppTextStyles.labelLg.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  AppStrings.tr(opt.$2),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_sortBy == opt.$1)
                            const Icon(
                              Icons.check_circle,
                              color: AppColors.primaryContainer,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showFarmFormSheet(
    BuildContext context, {
    FarmModel? existingFarm,
  }) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final existingLocParts = (existingFarm?.location ?? '')
        .split('-')
        .map((e) => e.trim())
        .toList();
    final nameCtrl = TextEditingController(text: existingFarm?.name ?? '');
    String selectedGov =
        existingLocParts.isNotEmpty ? existingLocParts.first : '';
    String selectedDist =
        existingLocParts.length > 1 ? existingLocParts[1] : '';
    final addressCtrl = TextEditingController(
      text: (existingFarm != null &&
              existingFarm.regionSubtitle != existingFarm.location)
          ? existingFarm.regionSubtitle
          : '',
    );
    String? pickedImagePath;
    bool removeExistingImage = false;
    bool isSaving = false;
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final strings = AppStrings.of(sheetContext);
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Directionality(
              textDirection: strings.textDirection,
              child: Padding(
                padding: EdgeInsets.only(
                  right: 20,
                  left: 20,
                  top: 18,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  existingFarm == null
                                      ? strings.addFarmTitle
                                      : strings.editFarmTitle,
                                  style: AppTextStyles.headlineSm.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  existingFarm == null
                                      ? (strings.isAr
                                            ? AppStrings.tr('أدخل بيانات المزرعة الأساسية، ثم أضف الحقول من إدارة الحقول')
                                            : 'Enter basic farm details, then add fields from Manage Fields')
                                      : (strings.isAr
                                            ? AppStrings.tr('تحديث الاسم والموقع والعنوان التفصيلي للمزرعة')
                                            : 'Update farm name, location, and detailed address'),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: Icon(Icons.close, color: subColor),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Text(
                        '${strings.farmNameLabel} *',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: strings.isAr
                              ? AppStrings.tr('مثال: مزرعة مدرجات حراز العليا')
                              : 'e.g. Upper Haraz Terrace Farm',
                        ),
                      ),
                      const SizedBox(height: 12),
                      YemenLocationPicker(
                        key: const Key('farm_location_picker'),
                        initialGovernorate: selectedGov,
                        initialDistrict: selectedDist,
                        isRequired: true,
                        governorateFieldKey: const Key('farm_gov_picker'),
                        districtFieldKey: const Key('farm_dist_picker'),
                        onChanged: (gov, dist) {
                          setSheetState(() {
                            selectedGov = gov?.nameAr ?? '';
                            selectedDist = dist?.nameAr ?? '';
                            errorMsg = null;
                          });
                        },
                      ),
                      SizedBox(height: 12),
                      Text(
                        strings.farmDetailsAddressLabel,
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: addressCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('مثال: القرية / الطريق الرئيسي / المعلم القريب'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        AppStrings.tr('صورة المزرعة (اختياري - صورة واحدة فقط)'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _FarmImagePickerSection(
                        pickedImagePath: pickedImagePath,
                        existingImageUrl: removeExistingImage
                            ? null
                            : existingFarm?.imageUrl,
                        subColor: subColor,
                        onPick: (source) async {
                          try {
                            final picked = await ImagePicker().pickImage(
                              source: source,
                              maxWidth: 1280,
                              maxHeight: 1280,
                              imageQuality: 75,
                            );
                            if (picked != null && context.mounted) {
                              setSheetState(() {
                                pickedImagePath = picked.path;
                                removeExistingImage = false;
                                errorMsg = null;
                              });
                            }
                          } catch (_) {
                            if (context.mounted) {
                              setSheetState(() {
                                errorMsg = AppStrings.tr('تعذر اختيار الصورة، يرجى المحاولة مجدداً.');
                              });
                            }
                          }
                        },
                        onClear: () {
                          setSheetState(() {
                            pickedImagePath = null;
                            if (existingFarm?.imageUrl != null &&
                                existingFarm!.imageUrl!.isNotEmpty) {
                              removeExistingImage = true;
                            }
                          });
                        },
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorMsg!,
                          style: AppTextStyles.labelSm.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      final name = nameCtrl.text.trim();
                                      final gov = selectedGov.trim();
                                      final dist = selectedDist.trim();
                                      if (name.isEmpty ||
                                          gov.isEmpty ||
                                          dist.isEmpty) {
                                        setSheetState(() {
                                          errorMsg =
                                              strings.farmValidationRequired;
                                        });
                                        return;
                                      }
                                      setSheetState(() {
                                        isSaving = true;
                                        errorMsg = null;
                                      });
                                      final loc = '$gov - $dist';
                                      final addr = addressCtrl.text.trim();
                                      try {
                                        if (existingFarm == null) {
                                          await appState.addFarm(
                                            name: name,
                                            location: loc,
                                            address: addr,
                                            imagePath: pickedImagePath,
                                          );
                                        } else {
                                          await appState.updateFarm(
                                            existingFarm.id,
                                            name: name,
                                            location: loc,
                                            address: addr,
                                            imagePath: pickedImagePath,
                                            removeImage: removeExistingImage,
                                          );
                                        }
                                        if (sheetContext.mounted) {
                                          Navigator.of(sheetContext).pop();
                                        }
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                existingFarm == null
                                                    ? strings.farmSavedToast
                                                    : strings.farmUpdatedToast,
                                              ),
                                            ),
                                          );
                                        }
                                      } on ApiException catch (e) {
                                        if (context.mounted) {
                                          setSheetState(() {
                                            isSaving = false;
                                            errorMsg = e.localizedMessage(
                                              strings.isAr,
                                            );
                                          });
                                        }
                                      } catch (_) {
                                        if (context.mounted) {
                                          setSheetState(() {
                                            isSaving = false;
                                            errorMsg = strings.isAr
                                                ? AppStrings.tr('تعذر حفظ المزرعة، يرجى التحقق من الاتصال والصورة.')
                                                : 'Could not save the farm. Check connection and image.';
                                          });
                                        }
                                      }
                                    },
                              icon: isSaving
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check_circle_outline),
                              label: Text(
                                existingFarm == null
                                    ? strings.saveFarmLabel
                                    : strings.saveChangesLabel,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.of(sheetContext).pop(),
                              child: Text(AppStrings.tr('إلغاء')),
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

  /// Farm Details Bottom Sheet matching `agritech_12/code.html` lines 156-243.
  Future<void> _showFarmDetailsSheet(
    BuildContext context,
    FarmModel farm,
  ) async {
    final appState = AppStateScope.of(context);
    if (appState.currentUser != null && !appState.isSyncingData) {
      appState.refreshFarmMonitoring(farmId: farm.id);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final cardLowBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLow;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final maxHeight = MediaQuery.of(sheetContext).size.height * 0.88;
        return AnimatedBuilder(
          animation: appState,
          builder: (context, _) {
            final currentFarm = appState.farms.firstWhere(
              (f) => f.id == farm.id,
              orElse: () => farm,
            );
            final areaStr =
                currentFarm.areaHectares ==
                    currentFarm.areaHectares.truncateToDouble()
                ? currentFarm.areaHectares.toInt().toString()
                : currentFarm.areaHectares.toStringAsFixed(2);
            return Directionality(
              textDirection: AppStrings.of(context).textDirection,
              child: ConstrainedBox(
                key: const Key('farm_details_modal'),
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Drag Handle + Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 5,
                            decoration: BoxDecoration(
                              color: AppColors.outlineVariant.withValues(
                                alpha: 0.7,
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          SizedBox(height: 10),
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
                                        color: AppColors.primary.withValues(
                                          alpha: 0.1,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.info_outline,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        currentFarm.name,
                                        style: AppTextStyles.headlineSm
                                            .copyWith(
                                              color: textColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const Key(
                                  'farm_details_close_icon_button',
                                ),
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                icon: Icon(Icons.close, color: subColor),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // Scrollable Body
                    Flexible(
                      child: Scrollbar(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: _FarmBannerImage(
                                  farm: currentFarm,
                                  height: 140,
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Farm Attributes Card
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cardLowBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _DetailLine(
                                      label: AppStrings.tr('اسم المزرعة:'),
                                      value: currentFarm.name,
                                      textColor: AppColors.primary,
                                      subColor: subColor,
                                    ),
                                    const Divider(height: 18),
                                    _DetailLine(
                                      label: AppStrings.tr('الموقع:'),
                                      value: currentFarm.location,
                                      textColor: textColor,
                                      subColor: subColor,
                                    ),
                                    SizedBox(height: 10),
                                    _DetailLine(
                                      label: AppStrings.tr('إجمالي المساحة:'),
                                      value: AppStrings.tr('$areaStr هكتار'),
                                      textColor: AppColors.primary,
                                      subColor: subColor,
                                    ),
                                    SizedBox(height: 10),
                                    _DetailLine(
                                      label: AppStrings.tr('نوع المحصول:'),
                                      value: currentFarm.cropType,
                                      textColor: textColor,
                                      subColor: subColor,
                                    ),
                                    SizedBox(height: 10),
                                    _DetailLine(
                                      label: AppStrings.tr('عدد الحساسات المرتبطة:'),
                                      value: () {
                                        final fIdInt = int.tryParse(currentFarm.id);
                                        final iotCount = fIdInt == null
                                            ? 0
                                            : appState.iotSensors
                                                .where((s) => s.farmId == fIdInt)
                                                .length;
                                        final count = iotCount > 0
                                            ? iotCount
                                            : currentFarm.registeredSensors.length;
                                        return AppStrings.tr('$count حساسات');
                                      }(),
                                      textColor: AppColors.primary,
                                      subColor: subColor,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Fields CRUD Section (`الحقول والقطاعات`)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.grid_view_rounded,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        AppStrings.tr('الحقول والقطاعات (${currentFarm.fields.length})'),
                                        style: AppTextStyles.labelLg.copyWith(
                                          color: textColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  TextButton.icon(
                                    key: const Key('manage_fields_button'),
                                    onPressed: () {
                                      Navigator.of(sheetContext).pop();
                                      Navigator.of(context).pushNamed(
                                        AppRoutes.farmFields,
                                        arguments: currentFarm.id,
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 18,
                                    ),
                                    label: Text(AppStrings.tr('إدارة الحقول')),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (currentFarm.fields.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: cardLowBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.outlineVariant
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Text(
                                    AppStrings.tr('لا توجد حقول مضافة بعد. اضغط على "إدارة الحقول" لإضافة الحقول وتحديد المساحات والمحاصيل.'),
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                )
                              else
                                for (final field in currentFarm.fields) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: cardLowBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.outlineVariant
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                field.name,
                                                style: AppTextStyles.labelLg
                                                    .copyWith(
                                                      color: textColor,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              if (field.cropType.isNotEmpty)
                                                Text(
                                                  AppStrings.tr('المحصول: ${field.cropType}'),
                                                  style: AppTextStyles.bodySm
                                                      .copyWith(
                                                        color: subColor,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.badgeSoftGreen,
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            AppStrings.tr(field.areaDisplayLabel),
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color: AppColors.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],

                              const SizedBox(height: 8),

                              // Connected Sensors Sub-list (`الحساسات الميدانية النشطة`)
                              Row(
                                children: [
                                  const Icon(
                                    Icons.sensors,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppStrings.tr('الحساسات الميدانية النشطة'),
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Builder(
                                builder: (context) {
                                  final isAr = AppStrings.of(context).isAr;
                                  final fIdInt = int.tryParse(currentFarm.id);
                                  final liveSensors = fIdInt == null
                                      ? const []
                                      : appState.iotSensors
                                          .where((s) => s.farmId == fIdInt)
                                          .toList();
                                  final displaySensors = liveSensors.isNotEmpty
                                      ? liveSensors
                                          .map(
                                            (s) => FarmSensorSummaryModel(
                                              sensorId: s.id,
                                              fieldId: '${s.fieldId}',
                                              fieldName: s.fieldName,
                                              serialNumber: s.serialNumber,
                                              sensorType: s.sensorType,
                                              name: s.displayName(isAr),
                                              type: s.isDht22
                                                  ? 'temp'
                                                  : (s.isYl69 ? 'soil' : 'sensor'),
                                              statusLabel: s.localizedConnectionState(isAr),
                                              isConnected: s.isConnected,
                                              latestReadingText: s.latestReading != null
                                                  ? s.latestReading!.formattedSummary(isAr)
                                                  : '',
                                            ),
                                          )
                                          .toList()
                                      : currentFarm.registeredSensors;
                                  if (displaySensors.isEmpty) {
                                    return Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: cardLowBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.outlineVariant
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Text(
                                        AppStrings.tr('لا توجد حساسات مرتبطة بحقول هذه المزرعة بعد.'),
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                    );
                                  }
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (final s in displaySensors) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cardLowBg,
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(
                                              color: AppColors.outlineVariant
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                s.type == 'soil'
                                                    ? Icons.water_drop_outlined
                                                    : s.type == 'temp'
                                                        ? Icons.device_thermostat
                                                        : Icons.sensors,
                                                size: 18,
                                                color: s.type == 'temp'
                                                    ? AppColors.secondary
                                                    : AppColors.primary,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      s.name,
                                                      style: AppTextStyles.bodySm.copyWith(
                                                        color: textColor,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                                    Text(
                                                      [
                                                        if (s.fieldName.isNotEmpty) s.fieldName,
                                                        if (s.serialNumber.isNotEmpty) s.serialNumber,
                                                      ].join(' • '),
                                                      style: AppTextStyles.labelSm.copyWith(
                                                        color: subColor,
                                                      ),
                                                    ),
                                                    Text(
                                                      s.latestReadingText.isNotEmpty
                                                          ? AppStrings.tr('آخر قراءة: ${s.latestReadingText}')
                                                          : AppStrings.tr('لا توجد قراءة بعد'),
                                                      style: AppTextStyles.labelSm.copyWith(
                                                        color: s.latestReadingText.isNotEmpty
                                                            ? AppColors.primary
                                                            : subColor,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: s.isConnected
                                                      ? AppColors.badgeSoftGreen
                                                      : const Color(0xFFFEF3C7),
                                                  borderRadius: BorderRadius.circular(99),
                                                ),
                                                child: Text(
                                                  AppStrings.tr(s.statusLabel),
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
                                        const SizedBox(height: 8),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const Divider(height: 1),
                    // Action Buttons
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _showFarmFormSheet(
                                  context,
                                  existingFarm: currentFarm,
                                );
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: Text(AppStrings.tr('تعديل المزرعة')),
                            ),
                          ),
                          SizedBox(width: 8),
                          IconButton(
                            key: const Key('farm_details_delete_button'),
                            tooltip: AppStrings.tr('حذف المزرعة'),
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.error.withValues(
                                alpha: 0.12,
                              ),
                              foregroundColor: AppColors.error,
                            ),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: sheetContext,
                                builder: (dCtx) => Directionality(
                                  textDirection: AppStrings.of(context).textDirection,
                                  child: AlertDialog(
                                    title: Text(AppStrings.tr('حذف المزرعة')),
                                    content: Text(
                                      AppStrings.tr('هل تريد حذف "${currentFarm.name}"؟'),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(false),
                                        child: Text(AppStrings.tr('إلغاء')),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.error,
                                        ),
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(true),
                                        child: Text(AppStrings.tr('حذف')),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (ok != true) return;
                              try {
                                await appState.deleteFarm(currentFarm.id);
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                              } on ApiException catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(e.userMessageAr)),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('farm_details_close_button'),
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              child: Text(AppStrings.tr('إغلاق')),
                            ),
                          ),
                        ],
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

    final sortedFarms = _sortedFarms(appState.farms);
    final totalArea = appState.farms.fold<double>(
      0,
      (sum, f) => sum + f.areaHectares,
    );
    final totalSensors = appState.farms.fold<int>(
      0,
      (sum, f) => sum + f.connectedSensors,
    );

    final strings = AppStrings.of(context);
    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            AgriTechInternalHeader(
              title: strings.myFarmsTitle,
              subtitle: strings.myFarmsSubtitle,
              showBackButton: false,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Agricultural Overview Card (`نظرة عامة على الرقعة الزراعية`)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                AppStrings.tr('نظرة عامة على الرقعة الزراعية'),
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () async {
                                await appState.syncFromServer();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppStrings.tr('تم تحديث إحصائيات المزارع والحساسات'),
                                    ),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.sync,
                                  size: 18,
                                  color: AppColors.primaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _OverviewStatTile(
                                value: '${appState.farms.length}',
                                label: AppStrings.tr('مزارع مسجلة'),
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: _OverviewStatTile(
                                value: totalArea.toStringAsFixed(1),
                                label: AppStrings.tr('هكتار بن'),
                                isDark: isDark,
                                textColor: AppColors.primaryContainer,
                                subColor: subColor,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: _OverviewStatTile(
                                value: '$totalSensors',
                                label: AppStrings.tr('حساس نشط'),
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Primary CTA Button: `إضافة مزرعة جديدة`
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                    ),
                    onPressed: () => _showFarmFormSheet(context),
                    icon: const Icon(Icons.add_circle_outline, size: 22),
                    label: Text(
                      AppStrings.tr('إضافة مزرعة جديدة'),
                      style: AppTextStyles.labelLg.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Section Header: `المزارع الموثقة (٣)` + Sort Button
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        AppStrings.tr('المزارع الموثقة (${sortedFarms.length})'),
                        style: AppTextStyles.headlineSm.copyWith(
                          color: textColor,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showSortSheet(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.outlineVariant.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.sort,
                                size: 16,
                                color: AppColors.primaryContainer,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppStrings.tr('ترتيب حسب $_sortBy'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: AppColors.primaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 4. Farm Cards List
                  for (final farm in sortedFarms) ...[
                    _FarmCard(
                      farm: farm,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      isDark: isDark,
                      onViewDetails: () => _showFarmDetailsSheet(context, farm),
                      onEdit: () =>
                          _showFarmFormSheet(context, existingFarm: farm),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.farms,
        ),
      ),
    );
  }
}

class _OverviewStatTile extends StatelessWidget {
  const _OverviewStatTile({
    required this.value,
    required this.label,
    required this.isDark,
    required this.textColor,
    required this.subColor,
  });

  final String value;
  final String label;
  final bool isDark;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.inverseSurface
            : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.headlineMd.copyWith(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelSm.copyWith(
              color: subColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({
    required this.farm,
    required this.cardBg,
    required this.textColor,
    required this.subColor,
    required this.isDark,
    required this.onViewDetails,
    required this.onEdit,
  });

  final FarmModel farm;
  final Color cardBg;
  final Color textColor;
  final Color subColor;
  final bool isDark;
  final VoidCallback onViewDetails;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Image Banner with overlay badges & title
          SizedBox(
            height: 145,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _FarmBannerImage(farm: farm),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.15),
                        Colors.black.withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                ),
                // Top-Right Active Badge (`● نشطة`)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      farm.isActive ? AppStrings.tr('● نشطة') : AppStrings.tr('● غير نشطة'),
                      style: AppTextStyles.labelSm.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                // Bottom Row: Farm Name (Right) + Feature Badge (Left)
                Positioned(
                  right: 14,
                  left: 14,
                  bottom: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          farm.name,
                          style: AppTextStyles.headlineSm.copyWith(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          AppStrings.tr(farm.featureBadge),
                          style: AppTextStyles.labelSm.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Body: 3-column metrics + 2 action buttons
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _FarmMetricColumn(
                        icon: Icons.location_on_outlined,
                        label: AppStrings.tr('الموقع'),
                        value: farm.location,
                        textColor: textColor,
                        subColor: subColor,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: AppColors.outlineVariant.withValues(alpha: 0.4),
                    ),
                    Expanded(
                      child: _FarmMetricColumn(
                        icon: Icons.straighten,
                        label: AppStrings.tr('المساحة'),
                        value: AppStrings.tr('${farm.areaHectares} هكتار'),
                        textColor: textColor,
                        subColor: subColor,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: AppColors.outlineVariant.withValues(alpha: 0.4),
                    ),
                    Expanded(
                      child: _FarmMetricColumn(
                        icon: Icons.sensors,
                        label: AppStrings.tr('الحساسات'),
                        value: AppStrings.tr('${farm.connectedSensors} متصلة'),
                        textColor: AppColors.primaryContainer,
                        subColor: subColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        key: Key('farm_view_details_${farm.id}'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onViewDetails,
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: Text(
                          AppStrings.tr('عرض التفاصيل'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isDark
                              ? AppColors.inverseSurface
                              : AppColors.surfaceContainerLow,
                          foregroundColor: textColor,
                          minimumSize: const Size.fromHeight(44),
                          side: BorderSide(
                            color: AppColors.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onEdit,
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: textColor,
                        ),
                        label: Text(
                          AppStrings.tr('تعديل'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: Key('farm_manage_fields_${farm.id}'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          side: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.farmFields,
                          arguments: farm.id,
                        ),
                        icon: const Icon(
                          Icons.grid_view_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        label: Text(
                          AppStrings.tr('إدارة الحقول (${farm.fields.length})'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmMetricColumn extends StatelessWidget {
  const _FarmMetricColumn({
    required this.icon,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: subColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSm.copyWith(color: subColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.labelMd.copyWith(
            color: textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelSm.copyWith(color: subColor)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.left,
            style: AppTextStyles.labelMd.copyWith(
              color: textColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}


class _FarmBannerImage extends StatelessWidget {
  const _FarmBannerImage({required this.farm, this.height});

  final FarmModel farm;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      farm.bannerAsset,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
    );
    final url = farm.imageUrl?.trim() ?? '';
    if (url.isEmpty) {
      return fallback;
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    final file = File(url);
    if (!file.existsSync()) {
      return fallback;
    }
    return Image.file(
      file,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

class _FarmImagePickerSection extends StatelessWidget {
  const _FarmImagePickerSection({
    required this.pickedImagePath,
    required this.existingImageUrl,
    required this.subColor,
    required this.onPick,
    required this.onClear,
  });

  final String? pickedImagePath;
  final String? existingImageUrl;
  final Color subColor;
  final ValueChanged<ImageSource> onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final hasPicked = pickedImagePath != null && pickedImagePath!.isNotEmpty;
    final hasExisting = existingImageUrl != null && existingImageUrl!.isNotEmpty;
    final hasImage = hasPicked || hasExisting;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasImage)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: hasPicked
                      ? Image.file(
                          File(pickedImagePath!),
                          height: 130,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        )
                      : Image.network(
                          existingImageUrl!,
                          height: 130,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 130,
                            color: AppColors.surfaceContainer,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: subColor,
                            ),
                          ),
                        ),
                ),
                Positioned(
                  top: 6,
                  left: 6,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                      tooltip: AppStrings.tr('إزالة الصورة'),
                      onPressed: onClear,
                    ),
                  ),
                ),
              ],
            )
          else
            Container(
              height: 86,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, color: subColor, size: 26),
                  SizedBox(height: 4),
                  Text(
                    AppStrings.tr('اختر صورة واحدة للمزرعة (يتم ضغطها تلقائياً)'),
                    style: AppTextStyles.labelSm.copyWith(color: subColor),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onPick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(AppStrings.tr('المعرض')),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onPick(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: Text(AppStrings.tr('الكاميرا')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
