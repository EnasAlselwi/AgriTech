import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../services/location/yemen_location_service.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../shared/widgets/yemen_location_picker.dart';

/// Admin Screen 13: Admin Account (`حسابي / إدارة الحساب الشخصي`).
/// Matches the visual design and structure of Farmer `MyAccountPage` (`agritech_13`),
/// tailored for the Administrator profile with `AdminBottomNavigation` and
/// official 22-governorate / 333-district Yemen location selection.
class AdminAccountPage extends StatefulWidget {
  const AdminAccountPage({super.key, this.locationService});

  final YemenLocationService? locationService;

  @override
  State<AdminAccountPage> createState() => _AdminAccountPageState();
}

class _AdminAccountPageState extends State<AdminAccountPage> {
  YemenLocationService? _locationService;
  YemenGovernorate? _selectedGov;
  YemenDistrict? _selectedDist;
  String? _draftGovText;
  String? _draftDistText;
  bool _locationDirty = false;
  bool _isSavingLocation = false;
  String? _locationError;
  String _lastSyncedLocationKey = '';
  int _pickerRebuildVersion = 0;

  @override
  void initState() {
    super.initState();
    _locationService =
        widget.locationService ?? YemenLocationService.cachedInstance;
    if (_locationService == null) {
      _loadLocations();
    }
  }

  Future<void> _loadLocations() async {
    try {
      final svc = await YemenLocationService.load();
      if (!mounted) return;
      setState(() {
        _locationService = svc;
        _lastSyncedLocationKey = '';
      });
    } catch (_) {}
  }

  void _syncDraftFromAppState(AppState appState) {
    final key = '${appState.userGovernorate}||${appState.userDistrict}';
    if (_locationDirty || key == _lastSyncedLocationKey) return;
    _lastSyncedLocationKey = key;
    final svc = _locationService;
    if (svc != null) {
      final matchedGov = svc.findGovernorateByName(appState.userGovernorate);
      final matchedDist = svc.findDistrictByName(
        governorateId: matchedGov?.id,
        rawName: appState.userDistrict,
      );
      _selectedGov = matchedGov;
      _selectedDist = matchedDist;
      _draftGovText = matchedGov?.nameAr ?? appState.userGovernorate;
      _draftDistText = matchedDist?.nameAr ?? appState.userDistrict;
    } else {
      _draftGovText = appState.userGovernorate;
      _draftDistText = appState.userDistrict;
    }
  }

  String _formatLocalizedLocation(AppState appState, bool isAr) {
    final svc = _locationService;
    final rawGov = appState.userGovernorate.trim();
    final rawDist = appState.userDistrict.trim();
    if (rawGov.isEmpty && rawDist.isEmpty) {
      return isAr ? 'غير محدد' : 'Not set';
    }
    if (svc != null) {
      final gov = svc.findGovernorateByName(rawGov);
      final dist = svc.findDistrictByName(
        governorateId: gov?.id,
        rawName: rawDist,
      );
      final govText = gov?.displayName(isAr) ?? rawGov;
      final distText = dist?.displayName(isAr) ?? rawDist;
      if (govText.isNotEmpty && distText.isNotEmpty) {
        return isAr ? '$govText، $distText' : '$govText, $distText';
      }
      return govText.isNotEmpty ? govText : distText;
    }
    if (rawGov.isNotEmpty && rawDist.isNotEmpty) {
      return isAr ? '$rawGov، $rawDist' : '$rawGov, $rawDist';
    }
    return rawGov.isNotEmpty ? rawGov : rawDist;
  }

  Future<void> _saveSelectedLocation(AppState appState) async {
    final isAr = AppStrings.of(context).isAr;
    final govValue = _selectedGov?.nameAr ?? (_draftGovText ?? '').trim();
    final distValue = _selectedDist?.nameAr ?? (_draftDistText ?? '').trim();

    if (govValue.isEmpty) {
      setState(() {
        _locationError = isAr
            ? 'يرجى اختيار المحافظة أولاً.'
            : 'Please select a governorate first.';
      });
      return;
    }
    if (distValue.isEmpty) {
      setState(() {
        _locationError = isAr
            ? 'يرجى اختيار المديرية التابعة للمحافظة المحددة.'
            : 'Please select a district for the selected governorate.';
      });
      return;
    }

    setState(() {
      _isSavingLocation = true;
      _locationError = null;
    });
    try {
      await appState.updateProfile(
        fullName: appState.userFullName,
        email: appState.userEmail,
        phone: appState.userPhone,
        governorate: govValue,
        district: distValue,
      );
      if (!mounted) return;
      setState(() {
        _isSavingLocation = false;
        _locationDirty = false;
        _lastSyncedLocationKey = '$govValue||$distValue';
        _pickerRebuildVersion++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم حفظ موقع المقر الإداري بنجاح.'
                : 'Administrative location saved successfully.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingLocation = false;
        _locationError = e.localizedMessage(isAr);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSavingLocation = false;
        _locationError = isAr
            ? 'تعذر حفظ الموقع. يرجى المحاولة مرة أخرى.'
            : 'Could not save location. Please try again.';
      });
    }
  }

  Future<void> _showEditAdminProfileSheet(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final nameCtrl = TextEditingController(text: appState.userFullName);
    final phoneCtrl = TextEditingController(text: appState.userPhone);
    String sheetGov = appState.userGovernorate;
    String sheetDist = appState.userDistrict;
    bool isSaving = false;
    String? errorMessage;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final isAr = strings.isAr;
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
                            child: Text(
                              isAr
                                  ? 'تعديل بيانات مسؤول النظام'
                                  : 'Edit Administrator Profile',
                              style: AppTextStyles.headlineSm.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => Navigator.of(sheetContext).pop(),
                            icon: Icon(Icons.close, color: subColor),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Text(
                        isAr ? 'الاسم الكامل' : 'Full Name',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isAr ? 'رقم الهاتف الرسمي' : 'Official Phone Number',
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      YemenLocationPicker(
                        initialGovernorate: sheetGov,
                        initialDistrict: sheetDist,
                        isRequired: true,
                        locationService: _locationService,
                        governorateFieldKey: const Key(
                          'admin_sheet_governorate_picker',
                        ),
                        districtFieldKey: const Key(
                          'admin_sheet_district_picker',
                        ),
                        onChanged: (gov, dist) {
                          sheetGov = gov?.nameAr ?? '';
                          sheetDist = dist?.nameAr ?? '';
                        },
                      ),
                      const SizedBox(height: 18),
                      if (errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.errorSoftBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            errorMessage!,
                            style: AppTextStyles.bodySm.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      if (sheetGov.trim().isEmpty) {
                                        setSheetState(() {
                                          errorMessage = isAr
                                              ? 'يرجى اختيار المحافظة.'
                                              : 'Please select a governorate.';
                                        });
                                        return;
                                      }
                                      if (sheetDist.trim().isEmpty) {
                                        setSheetState(() {
                                          errorMessage = isAr
                                              ? 'يرجى اختيار المديرية.'
                                              : 'Please select a district.';
                                        });
                                        return;
                                      }
                                      setSheetState(() {
                                        isSaving = true;
                                        errorMessage = null;
                                      });
                                      try {
                                        await appState.updateProfile(
                                          fullName: nameCtrl.text.trim().isEmpty
                                              ? appState.userFullName
                                              : nameCtrl.text.trim(),
                                          email: appState.userEmail,
                                          phone: phoneCtrl.text.trim(),
                                          governorate: sheetGov.trim(),
                                          district: sheetDist.trim(),
                                        );
                                        if (mounted) {
                                          setState(() {
                                            _locationDirty = false;
                                            _lastSyncedLocationKey = '';
                                            _pickerRebuildVersion++;
                                          });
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
                                                isAr
                                                    ? 'تم حفظ بيانات حساب مسؤول النظام بنجاح'
                                                    : 'Administrator profile saved successfully.',
                                              ),
                                            ),
                                          );
                                        }
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage = e.localizedMessage(
                                            isAr,
                                          );
                                        });
                                      } catch (_) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage = isAr
                                              ? 'تعذر حفظ التعديلات. يرجى المحاولة مرة أخرى.'
                                              : 'Could not save changes. Please try again.';
                                        });
                                      }
                                    },
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check, size: 18),
                              label: Text(
                                isSaving
                                    ? (isAr ? 'جاري الحفظ...' : 'Saving...')
                                    : (isAr ? 'حفظ التعديلات' : 'Save Changes'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.of(sheetContext).pop(),
                              child: Text(isAr ? 'إلغاء' : 'Cancel'),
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

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    final isAr = strings.isAr;
    _syncDraftFromAppState(appState);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        backgroundColor: isDark
            ? AppColors.onSurface
            : AppColors.authBannerBackground,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.account,
        ),
        body: Column(
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'حسابي' : 'My Account',
              subtitle: isAr
                  ? 'إدارة الحساب الشخصي وصلاحيات مسؤول النظام'
                  : 'Manage personal account and administrator privileges',
              showBackButton: false,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Admin Profile Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer.withValues(
                                  alpha: 0.12,
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryContainer.withValues(
                                    alpha: 0.35,
                                  ),
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 42,
                                color: AppColors.primaryContainer,
                              ),
                            ),
                            Positioned(
                              bottom: 2,
                              right: 2,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: cardBg, width: 2),
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          appState.userFullName,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            appState.userEmail,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3 Admin KPI Stat Tiles
                        Row(
                          children: [
                            Expanded(
                              child: _AdminStatTile(
                                value: '${appState.adminFarmers.length}',
                                label: isAr ? 'المزارعون' : 'Farmers',
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _AdminStatTile(
                                value: isAr
                                    ? '${appState.adminDevices.length} جهاز'
                                    : '${appState.adminDevices.length}',
                                label: isAr ? 'الأجهزة' : 'Devices',
                                isDark: isDark,
                                textColor: AppColors.primaryContainer,
                                subColor: subColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _AdminStatTile(
                                value: '${appState.adminProducts.length}',
                                label: isAr ? 'المنتجات' : 'Products',
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const Key('admin_edit_profile_btn'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryContainer,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () =>
                                _showEditAdminProfileSheet(context),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: Text(
                              isAr ? 'تعديل الملف الشخصي' : 'Edit Profile',
                              style: AppTextStyles.labelLg.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Account Data Card (`بيانات الحساب`) — Settings button intentionally removed;
                  // Settings remains accessible from the top header icon.
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.badge_outlined,
                              color: AppColors.primaryContainer,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAr ? 'بيانات الحساب' : 'Account Information',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: textColor,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.person_outline,
                          label: isAr ? 'الاسم الكامل' : 'Full Name',
                          value: appState.userFullName,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.mail_outline,
                          label: isAr ? 'البريد الإلكتروني' : 'Email Address',
                          value: appState.userEmail,
                          isLtr: true,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.phone_outlined,
                          label: isAr ? 'رقم الهاتف' : 'Phone Number',
                          value: appState.userPhone,
                          isLtr: true,
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: AppColors.primaryContainer,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? 'صفة الحساب (غير قابلة للتعديل الذاتي)'
                                        : 'Account Role (Not Self-Editable)',
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryFixed,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      isAr
                                          ? '● ${appState.userRole} (Admin)'
                                          : '● Administrator (Admin)',
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _AdminAccountDataRow(
                          icon: Icons.location_on_outlined,
                          label: isAr
                              ? 'المقر الإداري'
                              : 'Administrative Location',
                          value: _formatLocalizedLocation(appState, isAr),
                          textColor: textColor,
                          subColor: subColor,
                        ),
                        const SizedBox(height: 14),
                        YemenLocationPicker(
                          key: ValueKey(
                            'admin_loc_${_pickerRebuildVersion}_${appState.userGovernorate}_${appState.userDistrict}',
                          ),
                          initialGovernorate: appState.userGovernorate,
                          initialDistrict: appState.userDistrict,
                          isRequired: true,
                          locationService: _locationService,
                          governorateFieldKey: const Key(
                            'admin_governorate_picker',
                          ),
                          districtFieldKey: const Key('admin_district_picker'),
                          onChanged: (gov, dist) {
                            setState(() {
                              _selectedGov = gov;
                              _selectedDist = dist;
                              _draftGovText = gov?.nameAr ?? '';
                              _draftDistText = dist?.nameAr ?? '';
                              _locationDirty = true;
                              _locationError = null;
                            });
                          },
                        ),
                        if (_locationError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _locationError!,
                            style: AppTextStyles.bodySm.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          key: const Key('admin_save_location_btn'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryContainer,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _isSavingLocation
                              ? null
                              : () => _saveSelectedLocation(appState),
                          icon: _isSavingLocation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined, size: 18),
                          label: Text(
                            _isSavingLocation
                                ? (isAr ? 'جاري الحفظ...' : 'Saving...')
                                : (isAr ? 'حفظ الموقع' : 'Save Location'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Soft Red Logout Button (`تسجيل الخروج`)
                  ElevatedButton.icon(
                    key: const Key('admin_account_logout_btn'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.errorSoftBackground,
                      foregroundColor: const Color(0xFFB91C1C),
                      elevation: 0,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: const Color(
                            0xFFB91C1C,
                          ).withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    onPressed: () => showAgriTechLogoutDialog(context),
                    icon: const Icon(Icons.logout, size: 20),
                    label: Text(
                      isAr ? 'تسجيل الخروج' : 'Log Out',
                      style: AppTextStyles.labelLg.copyWith(
                        color: const Color(0xFFB91C1C),
                        fontWeight: FontWeight.w700,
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

class _AdminStatTile extends StatelessWidget {
  const _AdminStatTile({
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
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.onSurface : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.labelLg.copyWith(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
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

class _AdminAccountDataRow extends StatelessWidget {
  const _AdminAccountDataRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.isLtr = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primaryContainer, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelSm.copyWith(color: subColor),
              ),
              const SizedBox(height: 2),
              isLtr
                  ? Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value,
                        style: AppTextStyles.labelLg.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : Text(
                      value,
                      style: AppTextStyles.labelLg.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
  }
}
