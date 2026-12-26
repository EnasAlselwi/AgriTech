import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../shared/widgets/yemen_location_picker.dart';

/// Screen 13 (`agritech_13` — My Account / `حسابي`).
/// Reproduces `design_reference/stitch_agritech_mobile_auth_redesign/agritech_13/screen.png`
/// and `code.html`.
class MyAccountPage extends StatelessWidget {
  const MyAccountPage({super.key});

  Future<void> _showEditProfileSheet(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final nameCtrl = TextEditingController(text: appState.userFullName);
    final emailCtrl = TextEditingController(text: appState.userEmail);
    final phoneCtrl = TextEditingController(text: appState.userPhone);
    String selectedGov = appState.userGovernorate;
    String selectedDist = appState.userDistrict;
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
                          Text(
                            strings.editProfileTitle,
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: Icon(Icons.close, color: subColor),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Text(
                        strings.fullNameLabel,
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
                        strings.emailLabel,
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: emailCtrl,
                          readOnly: true,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.mail_outline),
                            helperText: strings.emailCannotEditHelper,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.phoneLabel,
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
                      const SizedBox(height: 12),
                      YemenLocationPicker(
                        key: const Key('account_location_picker'),
                        initialGovernorate: selectedGov,
                        initialDistrict: selectedDist,
                        isRequired: false,
                        governorateFieldKey: const Key('account_gov_picker'),
                        districtFieldKey: const Key('account_dist_picker'),
                        onChanged: (gov, dist) {
                          setSheetState(() {
                            selectedGov = gov?.nameAr ?? '';
                            selectedDist = dist?.nameAr ?? '';
                            errorMessage = null;
                          });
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
                              key: const Key('account_save_profile_button'),
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      if (selectedGov.isNotEmpty &&
                                          selectedDist.isEmpty) {
                                        setSheetState(() {
                                          errorMessage = strings.isAr
                                              ? AppStrings.tr('يرجى اختيار المديرية بعد تغيير المحافظة.')
                                              : 'Please select a district after changing the governorate.';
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
                                          governorate: selectedGov,
                                          district: selectedDist,
                                        );
                                        if (sheetContext.mounted) {
                                          Navigator.of(sheetContext).pop();
                                        }
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                strings.profileSavedToast,
                                              ),
                                            ),
                                          );
                                        }
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage = e.localizedMessage(
                                            strings.isAr,
                                          );
                                        });
                                      } catch (_) {
                                        setSheetState(() {
                                          isSaving = false;
                                          errorMessage =
                                              strings.profileSaveError;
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
                                    ? strings.savingLabel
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
                              child: Text(strings.cancelLabel),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    final totalSensors = appState.farms.fold<int>(
      0,
      (sum, f) => sum + f.connectedSensors,
    );

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
      backgroundColor: isDark
          ? AppColors.onSurface
          : AppColors.authBannerBackground,
      body: Column(
        children: [
          AgriTechInternalHeader(
            title: strings.myAccountTitle,
            subtitle: strings.myAccountSubtitle,
            showBackButton: false,
          ),
          AgriTechWhiteSheetContainer(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Profile Hero Card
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
                      // Circular Avatar with Verified Badge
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
                              Icons.person_outline,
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
                        appState.currentUser == null &&
                                appState.userFullName == 'مستخدم جديد'
                            ? AppStrings.tr('مستخدم جديد')
                            : appState.userFullName,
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
                          style: AppTextStyles.bodyMd.copyWith(color: subColor),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3 Stat Tiles
                      Row(
                        children: [
                          Expanded(
                            child: _AccountStatTile(
                              value: '${appState.farms.length}',
                              label: strings.isAr ? 'المزارع' : 'Farms',
                              isDark: isDark,
                              textColor: textColor,
                              subColor: subColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _AccountStatTile(
                              value: () {
                                final total = appState.farms.fold<double>(
                                  0,
                                  (sum, f) => sum + f.areaHectares,
                                );
                                final formatted =
                                    total == total.truncateToDouble()
                                        ? total.toInt().toString()
                                        : total.toStringAsFixed(1);
                                return strings.isAr
                                    ? AppStrings.tr('$formatted هكتار')
                                    : '$formatted ha';
                              }(),
                              label: strings.isAr ? 'المساحة' : 'Area',
                              isDark: isDark,
                              textColor: AppColors.primaryContainer,
                              subColor: subColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _AccountStatTile(
                              value: '$totalSensors',
                              label: strings.isAr ? 'الحساسات' : 'Sensors',
                              isDark: isDark,
                              textColor: textColor,
                              subColor: subColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Edit Profile Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          key: const Key('account_edit_profile_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryContainer,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => _showEditProfileSheet(context),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(
                            strings.editProfileTitle,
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

                // 2. Account Data Card (`بيانات الحساب`)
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
                          Text(
                            strings.accountDataHeading,
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      _AccountDataRow(
                        icon: Icons.person_outline,
                        label: strings.fullNameLabel,
                        value: appState.currentUser == null &&
                                appState.userFullName == 'مستخدم جديد'
                            ? AppStrings.tr('مستخدم جديد')
                            : appState.userFullName,
                        textColor: textColor,
                        subColor: subColor,
                      ),
                      const Divider(height: 20),
                      _AccountDataRow(
                        icon: Icons.mail_outline,
                        label: strings.emailLabel,
                        value: appState.userEmail,
                        isLtr: true,
                        textColor: textColor,
                        subColor: subColor,
                      ),
                      const Divider(height: 20),
                      _AccountDataRow(
                        icon: Icons.phone_outlined,
                        label: strings.phoneLabel,
                        value: appState.userPhone.trim().isEmpty
                            ? strings.phoneNotAddedYet
                            : appState.userPhone,
                        isLtr: true,
                        textColor: textColor,
                        subColor: subColor,
                      ),
                      if (appState.currentUser != null) ...[
                        const Divider(height: 20),
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color:
                                    (appState.currentUser!.isEmailVerified
                                            ? AppColors.primaryContainer
                                            : Colors.orange)
                                        .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                appState.currentUser!.isEmailVerified
                                    ? Icons.mark_email_read_outlined
                                    : Icons.mark_email_unread_outlined,
                                color: appState.currentUser!.isEmailVerified
                                    ? AppColors.primaryContainer
                                    : Colors.orange.shade700,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.emailStatusLabel,
                                    style: AppTextStyles.labelSm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    appState.currentUser!.isEmailVerified
                                        ? strings.emailVerifiedBadge
                                        : strings.emailUnverifiedBadge,
                                    style: AppTextStyles.bodyMd.copyWith(
                                      color:
                                          appState.currentUser!.isEmailVerified
                                          ? AppColors.primaryContainer
                                          : Colors.orange.shade800,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!appState.currentUser!.isEmailVerified)
                              TextButton(
                                onPressed: () =>
                                    _showVerifyEmailDialog(context),
                                child: Text(strings.verifyActionLabel),
                              ),
                          ],
                        ),
                      ],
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
                                  strings.accountRoleLabel,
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
                                    '● ${strings.roleDisplayLabel(appState.userRole)}',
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
                      _AccountDataRow(
                        icon: Icons.location_on_outlined,
                        label: strings.farmerLocationLabel,
                        value:
                            appState.userGovernorate.trim().isEmpty &&
                                appState.userDistrict.trim().isEmpty
                            ? (strings.isAr ? 'غير محدد بعد' : 'Not set yet')
                            : (strings.isAr
                                  ? '${appState.userGovernorate}، ${appState.userDistrict}'
                                  : '${appState.userGovernorate}, ${appState.userDistrict}'),
                        textColor: textColor,
                        subColor: subColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Security & Account Actions
                if (appState.currentUser != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showChangePasswordSheet(context),
                          icon: const Icon(Icons.lock_reset_outlined, size: 18),
                          label: Text(
                            strings.changePasswordLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _confirmLogoutAll(context),
                          icon: const Icon(Icons.devices_other, size: 18),
                          label: Text(
                            strings.logoutAllDevicesLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],

                // 3. Soft Red Logout Button
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.errorSoftBackground,
                    foregroundColor: const Color(0xFFB91C1C),
                    elevation: 0,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: const Color(0xFFB91C1C).withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                  onPressed: () => showAgriTechLogoutDialog(context),
                  icon: const Icon(Icons.logout, size: 20),
                  label: Text(
                    strings.logoutTitle,
                    style: AppTextStyles.labelLg.copyWith(
                      color: const Color(0xFFB91C1C),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (appState.currentUser != null) ...[
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () => _confirmDeleteAccount(context),
                    icon: const Icon(
                      Icons.delete_forever_outlined,
                      color: AppColors.error,
                      size: 18,
                    ),
                    label: Text(
                      strings.deleteAccountLabel,
                      style: AppTextStyles.labelMd.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AgriTechBottomNav(
        currentTab: AgriTechNavTab.account,
      ),
      ),
    );
  }

  Future<void> _showVerifyEmailDialog(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final codeCtrl = TextEditingController();
    bool sending = true;
    bool verifying = false;
    String? delivery;
    String? errorMsg;

    try {
      delivery = await appState.sendEmailVerificationCode();
      sending = false;
    } on ApiException catch (e) {
      sending = false;
      delivery = 'failed';
      errorMsg = e.userMessageAr;
    }

    if (!context.mounted) return;
    final statusText = sending
        ? AppStrings.tr('جاري إرسال رمز التحقق...')
        : (delivery == 'failed'
              ? AppStrings.tr('تعذر إرسال رمز التحقق إلى ${appState.userEmail}. تحقق من إعدادات البريد ثم أعد المحاولة.')
              : (delivery == 'logged_locally'
                    ? AppStrings.tr('تم توليد رمز التحقق في سجل الخادم فقط (MAIL_MAILER=log). لم تُرسل رسالة إلى ${appState.userEmail} لأن إعدادات SMTP غير مهيأة.')
                    : AppStrings.tr('تم قبول رمز تحقق مكون من 6 أرقام للإرسال إلى ${appState.userEmail}')));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDlgState) => Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: AlertDialog(
            title: Text(AppStrings.of(context).verifyEmailTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  statusText,
                  style: AppTextStyles.bodySm,
                ),
                SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: AppStrings.tr('رمز التحقق'),
                    hintText: '123456',
                    counterText: '',
                  ),
                ),
                if (errorMsg != null) ...[
                  SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.error),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(AppStrings.tr('إلغاء')),
              ),
              ElevatedButton(
                onPressed: verifying
                    ? null
                    : () async {
                        if (codeCtrl.text.trim().length != 6) {
                          setDlgState(
                            () => errorMsg = AppStrings.tr('أدخل رمزاً مكوناً من 6 أرقام.'),
                          );
                          return;
                        }
                        setDlgState(() {
                          verifying = true;
                          errorMsg = null;
                        });
                        try {
                          await appState.verifyEmailCode(
                            code: codeCtrl.text.trim(),
                          );
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.tr('تم توثيق البريد الإلكتروني بنجاح.')),
                              ),
                            );
                          }
                        } on ApiException catch (e) {
                          setDlgState(() {
                            verifying = false;
                            errorMsg = e.userMessageAr;
                          });
                        }
                      },
                child: Text(verifying ? AppStrings.tr('جاري التحقق...') : AppStrings.tr('تأكيد')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChangePasswordSheet(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final currCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confCtrl = TextEditingController();
    bool saving = false;
    String? errMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetState) => Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.tr('تغيير كلمة المرور'),
                  style: AppTextStyles.headlineSm.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 14),
                TextField(
                  controller: currCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: AppStrings.tr('كلمة المرور الحالية'),
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: AppStrings.tr('كلمة المرور الجديدة (8 أحرف على الأقل)'),
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: confCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: AppStrings.tr('تأكيد كلمة المرور الجديدة'),
                  ),
                ),
                if (errMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errMsg!,
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (newCtrl.text.length < 8) {
                            setSheetState(
                              () => errMsg =
                                  AppStrings.tr('كلمة المرور الجديدة يجب أن تكون 8 أحرف على الأقل.'),
                            );
                            return;
                          }
                          if (newCtrl.text != confCtrl.text) {
                            setSheetState(
                              () => errMsg = AppStrings.tr('كلمتا المرور غير متطابقتين.'),
                            );
                            return;
                          }
                          setSheetState(() {
                            saving = true;
                            errMsg = null;
                          });
                          try {
                            await appState.changePassword(
                              currentPassword: currCtrl.text,
                              password: newCtrl.text,
                              passwordConfirmation: confCtrl.text,
                            );
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(AppStrings.tr('تم تغيير كلمة المرور بنجاح.')),
                                ),
                              );
                            }
                          } on ApiException catch (e) {
                            setSheetState(() {
                              saving = false;
                              errMsg = e.userMessageAr;
                            });
                          }
                        },
                  child: Text(saving ? AppStrings.tr('جاري الحفظ...') : AppStrings.tr('حفظ كلمة المرور')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogoutAll(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Directionality(
        textDirection: AppStrings.of(dlgCtx).textDirection,
        child: AlertDialog(
          title: Text(AppStrings.of(dlgCtx).logoutAllDevicesLabel),
          content: Text(
            AppStrings.tr('سيتم إنهاء جميع جلساتك النشطة على كل الأجهزة وإعادتك لشاشة تسجيل الدخول.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(AppStrings.tr('إلغاء')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: Text(AppStrings.tr('تأكيد')),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await appState.logoutAll();
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final appState = AppStateScope.of(context);
    final passCtrl = TextEditingController();
    String? errMsg;
    bool deleting = false;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (context, setDlgState) => Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: AlertDialog(
            title: Text(AppStrings.of(context).deleteAccountLabel),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppStrings.tr('سيؤدي هذا الإجراء إلى تعطيل حسابك وحذفه وإنهاء جميع الجلسات. أدخل كلمة المرور للتأكيد.'),
                ),
                SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(labelText: AppStrings.tr('كلمة المرور')),
                ),
                if (errMsg != null) ...[
                  SizedBox(height: 8),
                  Text(
                    errMsg!,
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.error),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(),
                child: Text(AppStrings.tr('إلغاء')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                ),
                onPressed: deleting
                    ? null
                    : () async {
                        setDlgState(() {
                          deleting = true;
                          errMsg = null;
                        });
                        try {
                          await appState.deleteAccount(password: passCtrl.text);
                          if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                          if (context.mounted) {
                            Navigator.of(context).pushNamedAndRemoveUntil(
                              AppRoutes.login,
                              (_) => false,
                            );
                          }
                        } on ApiException catch (e) {
                          setDlgState(() {
                            deleting = false;
                            errMsg = e.userMessageAr;
                          });
                        }
                      },
                child: Text(deleting ? AppStrings.tr('جاري الحذف...') : AppStrings.tr('حذف الحساب')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountStatTile extends StatelessWidget {
  const _AccountStatTile({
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

class _AccountDataRow extends StatelessWidget {
  const _AccountDataRow({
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
