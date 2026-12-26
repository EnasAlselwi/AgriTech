import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 8: Diagnosis Result (`نتيجة التشخيص`) — Faithful implementation of `agritech_6`.
class DiagnosisResultPage extends StatelessWidget {
  const DiagnosisResultPage({super.key});

  Widget _buildSampleImage(DiagnosisRecordModel? record, {BoxFit fit = BoxFit.cover}) {
    final fallback = Image.asset(
      record?.thumbnailAsset ?? 'lib/assets/images/sample_leaf_rust.png',
      fit: fit,
    );
    final localPath = record?.localImagePath?.trim() ?? '';
    if (localPath.isNotEmpty && File(localPath).existsSync()) {
      return Image.file(
        File(localPath),
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    final netUrl = record?.imageUrl?.trim() ?? '';
    if (netUrl.isNotEmpty) {
      return Image.network(
        netUrl,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return fallback;
  }

  void _showImageLightboxModal(BuildContext context, DiagnosisRecordModel? record) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Dialog(
            backgroundColor: AppColors.onSurface,
            insetPadding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppStrings.tr('تفاصيل العينة المفحوصة'),
                        style: AppTextStyles.labelLg.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: InteractiveViewer(
                      child: _buildSampleImage(record, fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.tr('اسحب للتحريك أو استخدم الإيماءات للمعاينة المجهرية'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelSm.copyWith(
                      color: Colors.white70,
                    ),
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
    final record = appState.activeDiagnosisResult ??
        (appState.diagnosisHistory.isNotEmpty
            ? appState.diagnosisHistory.first
            : null);
    final isHealthy = record?.statusType == 'healthy';
    final confPercent = record?.confidencePercent ?? 0;
    final confValue = (confPercent / 100.0).clamp(0.0, 1.0);
    final treatments = record?.treatments ?? const <DiagnosisTreatmentModel>[];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final cardBg = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLowest;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.diagnosis,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('نتيجة التشخيص'),
              subtitle: AppStrings.tr('تفاصيل تحليل صورة ورقة البن وتوصيات الحالة'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 1. Disease Summary & 94% Confidence Card ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.eco,
                                color: Color(0xFFB3F496),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isHealthy
                                          ? AppColors.badgeSoftGreen
                                          : const Color(0xFFFED6A7),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      record != null
                                          ? AppStrings.tr(record.statusLabel)
                                          : AppStrings.tr('بانتظار الفحص'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: isHealthy
                                            ? AppColors.primaryContainer
                                            : const Color(0xFF795B36),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    record != null
                                        ? AppStrings.tr(record.diseaseName)
                                        : AppStrings.tr('لا توجد نتيجة فحص بعد'),
                                    style: AppTextStyles.headlineSm.copyWith(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      record?.scientificName ?? '-',
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              children: [
                                SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        value: confValue,
                                        strokeWidth: 4.5,
                                        backgroundColor:
                                            AppColors.surfaceContainerHigh,
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                              AppColors.primaryContainer,
                                            ),
                                      ),
                                      Text(
                                        '$confPercent%',
                                        style: AppTextStyles.labelMd.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppStrings.tr('نسبة الثقة'),
                                  style: AppTextStyles.labelSm.copyWith(
                                    fontSize: 10,
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.inverseSurface
                                : AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 16,
                                    color: AppColors.primaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${AppStrings.tr('المزرعة:')} ',
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      record?.farmName ?? AppStrings.tr('غير محدد'),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.schedule,
                                    size: 16,
                                    color: AppColors.primaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${AppStrings.tr('الوقت:')} ',
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: subColor,
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      record != null
                                          ? AppStrings.tr(record.timestamp)
                                          : '-',
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.labelMd.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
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

                  const SizedBox(height: 16),

                  // --- 2. الصورة التي تم تحليلها ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.photo_camera_outlined,
                                  size: 18,
                                  color: AppColors.primaryContainer,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    AppStrings.tr('الصورة التي تم تحليلها'),
                                    style: AppTextStyles.labelLg.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.inverseSurface
                                    : AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                AppStrings.tr('معاينة عالية الدقة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => _showImageLightboxModal(context, record),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: _buildSampleImage(record),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // --- 3. طبيعة ووصف الحالة ---
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFED6A7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.info_outline,
                                size: 18,
                                color: AppColors.secondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.tr('طبيعة ووصف الحالة'),
                                style: AppTextStyles.labelLg.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          (record?.description.trim().isNotEmpty ?? false)
                              ? record!.description
                              : (isHealthy
                                    ? AppStrings.tr('أوراق البن تبدو بصحة ممتازة ولا توجد علامات إصابة فطرية أو حشرية.')
                                    : AppStrings.tr('تم رصد مؤشرات إصابة مرضية على الورقة المفحوصة؛ يُنصح بمراجعة التوصيات العلاجية ومتابعة المزرعة.')),
                          style: AppTextStyles.bodySm.copyWith(
                            color: subColor,
                            height: 1.65,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.tr('مستوى الخطورة'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          size: 16,
                                          color: AppColors.secondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            record != null
                                                ? AppStrings.tr(
                                                    record.severityLabel,
                                                  )
                                                : '-',
                                            style: AppTextStyles.labelMd
                                                .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: isHealthy
                                                      ? AppColors.primary
                                                      : AppColors.secondary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.inverseSurface
                                      : AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.tr('فترة الحضانة المحتملة'),
                                      style: AppTextStyles.labelSm.copyWith(
                                        color: subColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.history,
                                          size: 16,
                                          color: AppColors.primaryContainer,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            record != null
                                                ? AppStrings.tr(
                                                    record.incubationLabel,
                                                  )
                                                : '-',
                                            style: AppTextStyles.labelMd
                                                .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.primary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // --- 4. التوصيات العلاجية المعتمدة ---
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.health_and_safety_outlined,
                              size: 17,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              AppStrings.tr('التوصيات العلاجية المعتمدة'),
                              style: AppTextStyles.headlineSm.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        isHealthy
                            ? AppStrings.tr('حالة سليمة')
                            : AppStrings.tr('${treatments.length} إجراءات موصى بها'),
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.primaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  if (isHealthy)
                    _TreatmentItemCard(
                      icon: Icons.verified_outlined,
                      iconColor: AppColors.primary,
                      iconBg: const Color(0xFFB3F496),
                      title: AppStrings.tr('استمر في الوقاية والمتابعة الدورية'),
                      body:
                          AppStrings.tr('الأوراق سليمة حالياً. حافظ على انتظام الري والتهوية الجيدة والفحص الدوري للمحصول.'),
                    )
                  else if (treatments.isEmpty)
                    _TreatmentItemCard(
                      icon: Icons.healing_outlined,
                      iconColor: AppColors.primary,
                      iconBg: const Color(0xFFB3F496),
                      title: AppStrings.tr('الإجراء الموصى به'),
                      body: record != null
                          ? AppStrings.tr(record.actionSummary)
                          :
                          AppStrings.tr('راجع الإرشادات الزراعية المعتمدة وتواصل مع المشرف الزراعي عند الحاجة.'),
                    )
                  else
                    for (var i = 0; i < treatments.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _TreatmentItemCard(
                        icon: Icons.medical_services_outlined,
                        iconColor: AppColors.primary,
                        iconBg: const Color(0xFFB3F496),
                        title: treatments[i].name,
                        body: AppStrings.tr('نوع المعالجة: ${treatments[i].typeLabelAr}'),
                      ),
                    ],

                  const SizedBox(height: 14),

                  // --- 5. تنبيه الموثوقية والدقة ---
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.help_center_outlined,
                          size: 18,
                          color: subColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.tr('تنبيه الموثوقية والدقة'),
                                style: AppTextStyles.labelMd.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                record == null
                                    ? AppStrings.tr('لم يتم إجراء فحص بعد. التقط صورة لورقة البن لبدء التحليل.')
                                    : (record.isSynced
                                          ? AppStrings.tr(
                                              'تم فحص الصورة بنموذج الذكاء الاصطناعي (${record.modelVersion ?? 'v5'}) ومزامنة السجل مع المنصة.',
                                            )
                                          : AppStrings.tr('تم الفحص محلياً على الجهاز بنجاح، وسيتم رفع النتيجة عند توفر الاتصال بالخادم.')),
                                style: AppTextStyles.bodySm.copyWith(
                                  fontSize: 11.5,
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 18),

                  // --- 6. Bottom Buttons ---
                  ElevatedButton.icon(
                    key: const Key('diagnose_another_button'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pushReplacementNamed(AppRoutes.diagnosis),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(AppStrings.tr('تشخيص صورة أخرى')),
                  ),
                  SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('result_to_history_button'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.diagnosisHistory),
                    icon: const Icon(Icons.history_edu, size: 18),
                    label: Text(AppStrings.tr('عرض سجل التشخيصات')),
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

class _TreatmentItemCard extends StatelessWidget {
  const _TreatmentItemCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.onSurface : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.onSurfaceVariant : AppColors.borderOutline,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMd.copyWith(
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTextStyles.bodySm.copyWith(color: subColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
