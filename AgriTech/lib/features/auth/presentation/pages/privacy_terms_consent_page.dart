import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Mandatory post-login consent gate for farmers before entering the dashboard.
///
/// Requires explicit review/acceptance of the current versions of both the
/// Privacy Policy and Terms of Use. Persists acceptance offline-safely per
/// user ID via [AppState.acceptCurrentConsent] and re-prompts automatically
/// whenever either document version changes.
class PrivacyTermsConsentPage extends StatefulWidget {
  const PrivacyTermsConsentPage({super.key});

  @override
  State<PrivacyTermsConsentPage> createState() =>
      _PrivacyTermsConsentPageState();
}

class _PrivacyTermsConsentPageState extends State<PrivacyTermsConsentPage> {
  bool _privacyAccepted = false;
  bool _termsAccepted = false;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _canContinue => _privacyAccepted && _termsAccepted && !_isSaving;

  Future<void> _handleContinue() async {
    if (!_canContinue) return;
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await appState.acceptCurrentConsent();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = strings.consentSaveError;
      });
    }
  }

  Future<void> _handleSignOut() async {
    final appState = AppStateScope.of(context);
    await appState.logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark ? AppColors.onSurface : AppColors.surfaceContainerLow;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Directionality(
      textDirection: strings.textDirection,
      child: PopScope(
        canPop: false,
        child: Scaffold(
          key: const Key('privacy_terms_consent_page'),
          backgroundColor: bgColor,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AgriTechAuthHeader(
                title: strings.consentTitle,
                subtitle: strings.consentSubtitle,
              ),
              AgriTechWhiteSheetContainer(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Clear DRAFT banner (never invent legal claims)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.secondary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              strings.consentDraftBadge,
                              style: AppTextStyles.bodySm.copyWith(
                                color: isDark
                                    ? AppColors.inverseOnSurface
                                    : AppColors.secondary,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Document 1: Privacy Policy
                    _ConsentDocumentCard(
                      icon: Icons.policy_outlined,
                      title: strings.privacyPolicyTitle,
                      version: AppState.privacyPolicyVersion,
                      versionLabel: strings.consentVersionLabel,
                      readLabel: strings.consentReadDocument,
                      acceptLabel: strings.consentAcceptPrivacyLabel,
                      readButtonKey: const Key('consent_read_privacy_button'),
                      checkboxKey: const Key('consent_privacy_checkbox'),
                      accepted: _privacyAccepted,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      onReadTap: () => showAgriTechPrivacyModal(context),
                      onChanged: (val) =>
                          setState(() => _privacyAccepted = val ?? false),
                    ),
                    const SizedBox(height: 12),

                    // Document 2: Terms of Use
                    _ConsentDocumentCard(
                      icon: Icons.gavel_outlined,
                      title: strings.termsOfUseTitle,
                      version: AppState.termsOfUseVersion,
                      versionLabel: strings.consentVersionLabel,
                      readLabel: strings.consentReadDocument,
                      acceptLabel: strings.consentAcceptTermsLabel,
                      readButtonKey: const Key('consent_read_terms_button'),
                      checkboxKey: const Key('consent_terms_checkbox'),
                      accepted: _termsAccepted,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      onReadTap: () => showAgriTechTermsModal(context),
                      onChanged: (val) =>
                          setState(() => _termsAccepted = val ?? false),
                    ),
                    const SizedBox(height: 14),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.offline_pin_outlined,
                          size: 16,
                          color: subColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            strings.consentOfflineHint,
                            style: AppTextStyles.labelSm.copyWith(
                              color: subColor,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoftBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: AppTextStyles.bodySm.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    ElevatedButton.icon(
                      key: const Key('consent_continue_button'),
                      onPressed: _canContinue ? _handleContinue : null,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 20),
                      label: Text(
                        _isSaving
                            ? strings.savingLabel
                            : strings.consentContinueButton,
                        style: AppTextStyles.labelLg.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      key: const Key('consent_logout_button'),
                      onPressed: _isSaving ? null : _handleSignOut,
                      icon: const Icon(
                        Icons.logout,
                        size: 18,
                        color: AppColors.error,
                      ),
                      label: Text(
                        strings.consentSignOutButton,
                        style: AppTextStyles.labelMd.copyWith(
                          color: AppColors.error,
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
      ),
    );
  }
}

class _ConsentDocumentCard extends StatelessWidget {
  const _ConsentDocumentCard({
    required this.icon,
    required this.title,
    required this.version,
    required this.versionLabel,
    required this.readLabel,
    required this.acceptLabel,
    required this.readButtonKey,
    required this.checkboxKey,
    required this.accepted,
    required this.cardBg,
    required this.textColor,
    required this.subColor,
    required this.onReadTap,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String version;
  final String versionLabel;
  final String readLabel;
  final String acceptLabel;
  final Key readButtonKey;
  final Key checkboxKey;
  final bool accepted;
  final Color cardBg;
  final Color textColor;
  final Color subColor;
  final VoidCallback onReadTap;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accepted
              ? AppColors.primaryContainer
              : AppColors.outlineVariant.withValues(alpha: 0.5),
          width: accepted ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primaryContainer, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelLg.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$versionLabel: v$version',
                      style: AppTextStyles.labelSm.copyWith(color: subColor),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                key: readButtonKey,
                onPressed: onReadTap,
                icon: const Icon(Icons.open_in_new, size: 15),
                label: Text(
                  readLabel,
                  style: AppTextStyles.labelSm.copyWith(
                    color: AppColors.primaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onChanged(!accepted),
            child: Row(
              children: [
                Checkbox(
                  key: checkboxKey,
                  value: accepted,
                  activeColor: AppColors.primaryContainer,
                  onChanged: onChanged,
                ),
                Expanded(
                  child: Text(
                    acceptLabel,
                    style: AppTextStyles.bodySm.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w600,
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
