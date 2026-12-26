import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 10: Product Details (`تفاصيل المنتج`).
/// Faithful implementation of `design_reference/stitch_agritech_admin/.../agritech_4/code.html`
/// and `screen.png`.
class AdminProductDetailsPage extends StatefulWidget {
  const AdminProductDetailsPage({super.key});

  @override
  State<AdminProductDetailsPage> createState() =>
      _AdminProductDetailsPageState();
}

class _AdminProductDetailsPageState extends State<AdminProductDetailsPage> {
  int _selectedPhotoIndex = 0;
  bool _isModerating = false;

  Widget _buildSmartImage(
    String source,
    String fallbackAsset, {
    double? width,
    double? height,
  }) {
    final trimmed = source.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Image.asset(
          fallbackAsset,
          width: width,
          height: height,
          fit: BoxFit.cover,
        ),
      );
    }
    return Image.asset(
      trimmed.isNotEmpty ? trimmed : fallbackAsset,
      width: width,
      height: height,
      fit: BoxFit.cover,
    );
  }

  Future<void> _runModerationAction({
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    if (_isModerating) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isModerating = true);
    try {
      await action();
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(successMessage),
            backgroundColor: AppColors.primaryContainer,
          ),
        );
    } on ApiException catch (e) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.userMessageAr),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppStrings.tr('تعذر تنفيذ الإجراء على الخادم. يرجى المحاولة مجدداً.')),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _isModerating = false);
    }
  }

  Future<void> _showEditProductModal(
    BuildContext context,
    AdminProductItemModel product,
  ) async {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;

    final nameCtrl = TextEditingController(text: product.name);
    final priceCtrl = TextEditingController(text: product.priceLabel);
    final qtyCtrl = TextEditingController(text: product.quantityLabel);
    final descCtrl = TextEditingController(text: product.fullDescription);
    final categories = [
      AppStrings.tr('بن يمني'),
      AppStrings.tr('شتلات زراعية'),
      AppStrings.tr('أسمدة عضوية'),
      AppStrings.tr('مبيدات طبيعية'),
      AppStrings.tr('معدات زراعية'),
    ];
    String selectedCategory = categories.contains(product.category)
        ? product.category
        : categories.first;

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
              textDirection: AppStrings.of(context).textDirection,
              child: Padding(
                key: const Key('admin_edit_product_modal'),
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
                          Row(
                            children: [
                              const Icon(
                                Icons.edit_outlined,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppStrings.tr('تعديل بيانات المنتج'),
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: textColor,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      Text(
                        AppStrings.tr('اسم المنتج'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('admin_edit_product_name_field'),
                        controller: nameCtrl,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr('السعر'),
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(controller: priceCtrl),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr('الكمية المتاحة'),
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(controller: qtyCtrl),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.tr('الفئة'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: selectedCategory,
                        items: categories
                            .map(
                              (c) => DropdownMenuItem<String>(
                                value: c,
                                child: Text(
                                  c,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedCategory = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.tr('الوصف التفصيلي'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(controller: descCtrl, maxLines: 3),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              key: const Key('admin_save_product_edit_btn'),
                              onPressed: () {
                                appState.updateAdminProductDetails(
                                  product.id,
                                  name: nameCtrl.text.trim().isEmpty
                                      ? product.name
                                      : nameCtrl.text.trim(),
                                  priceLabel: priceCtrl.text.trim().isEmpty
                                      ? product.priceLabel
                                      : priceCtrl.text.trim(),
                                  quantityLabel: qtyCtrl.text.trim().isEmpty
                                      ? product.quantityLabel
                                      : qtyCtrl.text.trim(),
                                  category: selectedCategory,
                                  description: descCtrl.text.trim().isEmpty
                                      ? product.fullDescription
                                      : descCtrl.text.trim(),
                                );
                                Navigator.of(sheetContext).pop();
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      AppStrings.tr('تم حفظ تعديلات المنتج بنجاح'),
                                    ),
                                  ),
                                );
                              },
                              child: Text(AppStrings.tr('حفظ التعديلات')),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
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

  Future<void> _showTogglePublishDialog(
    BuildContext context,
    AdminProductItemModel product,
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

    final isPublished = product.isPublishedOnPlatform;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Dialog(
            key: const Key('admin_toggle_publish_dialog'),
            backgroundColor: cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEF3C7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFD97706),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isPublished
                        ? AppStrings.tr('تأكيد إيقاف النشر')
                        : AppStrings.tr('تأكيد إعادة تفعيل النشر'),
                    style: AppTextStyles.headlineSm.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isPublished
                        ? AppStrings.tr('سيتم إخفاء هذا المنتج مؤقتاً من سوق المنصة ولن يتمكن الزبائن من رؤيته حتى تتم إعادة تفعيله.')
                        : AppStrings.tr('سيصبح هذا المنتج ظاهراً لجميع الزوار والمزارعين على المنصة فوراً.'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySm.copyWith(color: subColor),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          key: const Key('admin_confirm_toggle_publish_btn'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                          ),
                          onPressed: _isModerating
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  Navigator.of(dialogContext).pop();
                                  setState(() => _isModerating = true);
                                  try {
                                    await appState.toggleAdminProductPublication(
                                      product.id,
                                    );
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isPublished
                                                ? AppStrings.tr('تم إيقاف نشر المنتج بنجاح')
                                                : AppStrings.tr('تمت إعادة تفعيل ونشر المنتج بنجاح'),
                                          ),
                                          backgroundColor:
                                              AppColors.primaryContainer,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } on ApiException catch (e) {
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(e.userMessageAr),
                                          backgroundColor: AppColors.error,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } catch (_) {
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            AppStrings.tr('تعذر تحديث حالة نشر المنتج على الخادم.'),
                                          ),
                                          backgroundColor: AppColors.error,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isModerating = false);
                                    }
                                  }
                                },
                          child: Text(AppStrings.tr('تأكيد الإجراء')),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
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
  }

  Future<void> _showDeleteProductDialog(
    BuildContext context,
    AdminProductItemModel product,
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

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Dialog(
            key: const Key('admin_delete_product_dialog'),
            backgroundColor: cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: AppColors.errorSoftBackground,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.delete_outline,
                      color: AppColors.error,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.tr('تأكيد حذف المنتج'),
                    style: AppTextStyles.headlineSm.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppStrings.tr('هل أنت متأكد من رغبتك في حذف هذا المنتج نهائياً من المنصة وقاعدة البيانات؟'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySm.copyWith(color: subColor),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          key: const Key('admin_confirm_delete_product_btn'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          onPressed: _isModerating
                              ? null
                              : () async {
                                  final code = product.code;
                                  final messenger = ScaffoldMessenger.of(context);
                                  final nav = Navigator.of(context);
                                  Navigator.of(dialogContext).pop();
                                  setState(() => _isModerating = true);
                                  try {
                                    await appState.deleteAdminProduct(
                                      product.id,
                                    );
                                    if (!mounted) return;
                                    if (nav.canPop()) {
                                      nav.pop();
                                    }
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            AppStrings.tr('تم حذف المنتج $code بنجاح'),
                                          ),
                                          backgroundColor:
                                              AppColors.primaryContainer,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } on ApiException catch (e) {
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(e.userMessageAr),
                                          backgroundColor: AppColors.error,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } catch (_) {
                                    if (!mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            AppStrings.tr('تعذر حذف المنتج من الخادم.'),
                                          ),
                                          backgroundColor: AppColors.error,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isModerating = false);
                                    }
                                  }
                                },
                          child: Text(AppStrings.tr('تأكيد الحذف')),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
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
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final product = appState.selectedAdminProduct;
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

    final photos = product.galleryUrls.isNotEmpty
        ? product.galleryUrls
        : (product.imageUrl != null && product.imageUrl!.trim().isNotEmpty
              ? [product.imageUrl!]
              : (product.galleryAssets.isNotEmpty
                    ? product.galleryAssets
                    : [product.imageAsset]));
    final safeIdx = _selectedPhotoIndex < photos.length
        ? _selectedPhotoIndex
        : 0;
    final Color statusBg;
    final Color statusFg;
    switch (product.reviewStatus) {
      case 'approved':
        statusBg = const Color(0xFFD1FAE5);
        statusFg = const Color(0xFF065F46);
      case 'pending':
        statusBg = const Color(0xFFFFF3E5);
        statusFg = const Color(0xFFD96700);
      case 'rejected':
        statusBg = const Color(0xFFFEEFEF);
        statusFg = const Color(0xFFC92A2A);
      case 'suspended':
      default:
        statusBg = const Color(0xFFF3F4F6);
        statusFg = const Color(0xFF4B5563);
    }

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.products,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('تفاصيل المنتج'),
              subtitle: AppStrings.tr('عرض كامل لبيانات المنتج وإجراءات المراجعة والنشر'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Main Product Data Card (Split 2-Columns: Right=Photos, Left=Product Details)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Right Side in RTL: Photo Gallery
                        SizedBox(
                          width: 132,
                          child: Column(
                            children: [
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: _buildSmartImage(
                                      photos[safeIdx],
                                      product.imageAsset,
                                      width: 132,
                                      height: 132,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.65,
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.image_outlined,
                                            size: 11,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            '(${safeIdx + 1}/${photos.length})',
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  fontSize: 9.5,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: List.generate(
                                  photos.length.clamp(1, 3),
                                  (idx) {
                                    final isSel = idx == safeIdx;
                                    return InkWell(
                                      onTap: () => setState(
                                        () => _selectedPhotoIndex = idx,
                                      ),
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: isSel
                                                ? AppColors.primary
                                                : borderColor,
                                            width: isSel ? 2 : 1,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: _buildSmartImage(
                                            photos[idx],
                                            product.imageAsset,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Left Side in RTL: Product Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      product.name,
                                      style: AppTextStyles.headlineSm.copyWith(
                                        fontSize: 16,
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.verified,
                                    size: 17,
                                    color: Color(0xFF059669),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  InkWell(
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(text: product.code),
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            AppStrings.tr('تم نسخ كود المنتج ${product.code} بنجاح!'),
                                          ),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.inverseSurface
                                            : AppColors.surfaceContainerLow,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              product.code,
                                              style: AppTextStyles.labelSm
                                                  .copyWith(
                                                    fontSize: 10.5,
                                                    color: textColor,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.copy_outlined,
                                            size: 12,
                                            color: subColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '● ${product.reviewStatusLabelAr}',
                                      style: AppTextStyles.labelSm.copyWith(
                                        fontSize: 10,
                                        color: statusFg,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              _SpecRow(
                                icon: Icons.sell_outlined,
                                label: AppStrings.tr('الفئة:'),
                                value: product.category,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              const Divider(height: 10),
                              _SpecRow(
                                icon: Icons.monetization_on_outlined,
                                label: AppStrings.tr('السعر:'),
                                value: product.priceLabel,
                                valueColor: AppColors.primary,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              const Divider(height: 10),
                              _SpecRow(
                                icon: Icons.view_in_ar_outlined,
                                label: AppStrings.tr('الكمية:'),
                                value: product.quantityLabel,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              const Divider(height: 10),
                              _SpecRow(
                                icon: Icons.person_outline,
                                label: AppStrings.tr('المزارع:'),
                                value: product.farmerName,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                              const Divider(height: 10),
                              _SpecRow(
                                icon: Icons.calendar_today_outlined,
                                label: AppStrings.tr('تاريخ الإضافة:'),
                                value: product.addedDate,
                                textColor: textColor,
                                subColor: subColor,
                                isLtr: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 14),

                  // 2. Farm Details Card (`تفاصيل المزرعة`)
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
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.public,
                                size: 15,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppStrings.tr('تفاصيل المزرعة'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _FarmInfoLine(
                                    icon: Icons.domain_outlined,
                                    label: AppStrings.tr('المزرعة:'),
                                    value: product.farmName,
                                    valueColor: AppColors.primary,
                                    textColor: textColor,
                                    subColor: subColor,
                                  ),
                                  SizedBox(height: 6),
                                  _FarmInfoLine(
                                    icon: Icons.location_on_outlined,
                                    label: AppStrings.tr('الموقع:'),
                                    value: product.farmLocation,
                                    textColor: textColor,
                                    subColor: subColor,
                                  ),
                                  SizedBox(height: 6),
                                  _FarmInfoLine(
                                    icon: Icons.crop_free_outlined,
                                    label: AppStrings.tr('المساحة:'),
                                    value: product.farmArea,
                                    textColor: textColor,
                                    subColor: subColor,
                                  ),
                                  SizedBox(height: 6),
                                  _FarmInfoLine(
                                    icon: Icons.auto_awesome_outlined,
                                    label: AppStrings.tr('نوع الزراعة:'),
                                    value: product.farmCropType,
                                    valueColor: AppColors.primary,
                                    textColor: textColor,
                                    subColor: subColor,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _buildSmartImage(
                                product.farmImageUrl ?? '',
                                product.farmImageAsset,
                                width: 88,
                                height: 88,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 3. Product Description Card (`وصف المنتج`)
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
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.description_outlined,
                                size: 15,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppStrings.tr('وصف المنتج'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Text(
                          product.fullDescription,
                          style: AppTextStyles.bodySm.copyWith(
                            color: subColor,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 4. Platform Publishing Info Card (`معلومات النشر في المنصة`)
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
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.language,
                                size: 15,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppStrings.tr('معلومات النشر في المنصة'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.visibility_outlined,
                                  size: 16,
                                  color: Color(0xFF059669),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  AppStrings.tr('حالة الظهور:'),
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: product.isPublishedOnPlatform
                                    ? const Color(0xFFECFDF5)
                                    : AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                product.isPublishedOnPlatform
                                    ? AppStrings.tr('● ظاهر في المنصة')
                                    : AppStrings.tr('● مخفي من المنصة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: product.isPublishedOnPlatform
                                      ? const Color(0xFF047857)
                                      : subColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 15,
                                  color: subColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  AppStrings.tr('تاريخ النشر:'),
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                product.publishedDate,
                                style: AppTextStyles.labelMd.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.bar_chart_outlined,
                                  size: 16,
                                  color: subColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  AppStrings.tr('عدد المشاهدات:'),
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                AppStrings.tr('${product.viewsCount} مشاهدة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 14),

                  // 5. Product Actions Card (`إجراءات المنتج`)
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
                        Text(
                          AppStrings.tr('إجراءات المنتج'),
                          style: AppTextStyles.labelLg.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (product.reviewStatus != 'approved') ...[
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  key: const Key('admin_approve_product_btn'),
                                  onPressed: _isModerating
                                      ? null
                                      : () => _runModerationAction(
                                          action: () => appState
                                              .approveAdminProduct(product.id),
                                          successMessage:
                                              AppStrings.tr('تم اعتماد المنتج ونشره على المنصة بنجاح'),
                                        ),
                                  icon: const Icon(Icons.check, size: 16),
                                  label: Text(AppStrings.tr('اعتماد المنتج')),
                                ),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('admin_reject_product_btn'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: const BorderSide(
                                      color: AppColors.error,
                                    ),
                                  ),
                                  onPressed: _isModerating
                                      ? null
                                      : () => _runModerationAction(
                                          action: () => appState
                                              .rejectAdminProduct(product.id),
                                          successMessage: AppStrings.tr('تم رفض المنتج بنجاح'),
                                        ),
                                  icon: const Icon(Icons.close, size: 16),
                                  label: Text(AppStrings.tr('رفض المنتج')),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        // 3 equal buttons side-by-side from right to left (`agritech_4/screen.png`)
                        Row(
                          children: [
                            // 1. Right: تعديل البيانات
                            Expanded(
                              child: InkWell(
                                key: const Key('admin_product_edit_btn'),
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    _showEditProductModal(context, product),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.edit_outlined,
                                        size: 14,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          AppStrings.tr('تعديل البيانات'),
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.labelSm.copyWith(
                                            fontSize: 10.5,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 2. Center: إيقاف النشر / إعادة النشر
                            Expanded(
                              child: InkWell(
                                key: const Key(
                                  'admin_product_toggle_publish_btn',
                                ),
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    _showTogglePublishDialog(context, product),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: product.isPublishedOnPlatform
                                        ? const Color(0xFFFFFBEB)
                                        : const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: product.isPublishedOnPlatform
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFF34D399),
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        product.isPublishedOnPlatform
                                            ? Icons.pause_circle_outline
                                            : Icons.play_circle_outline,
                                        size: 14,
                                        color: product.isPublishedOnPlatform
                                            ? const Color(0xFFB45309)
                                            : const Color(0xFF047857),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          product.isPublishedOnPlatform
                                              ? AppStrings.tr('إيقاف النشر')
                                              : AppStrings.tr('إعادة النشر'),
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.labelSm.copyWith(
                                            fontSize: 10.5,
                                            color: product.isPublishedOnPlatform
                                                ? const Color(0xFFB45309)
                                                : const Color(0xFF047857),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 3. Left: حذف المنتج
                            Expanded(
                              child: InkWell(
                                key: const Key('admin_product_delete_btn'),
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    _showDeleteProductDialog(context, product),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF1F2),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFFDA4AF),
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.delete_outline,
                                        size: 14,
                                        color: Color(0xFFBE123C),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          AppStrings.tr('حذف المنتج'),
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.labelSm.copyWith(
                                            fontSize: 10.5,
                                            color: const Color(0xFFBE123C),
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
                      ],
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

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.valueColor,
    this.isLtr = false,
  });

  final IconData icon;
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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.labelSm.copyWith(
                fontSize: 10.5,
                color: subColor,
              ),
            ),
          ],
        ),
        const SizedBox(width: 6),
        Flexible(
          child: isLtr
              ? Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSm.copyWith(
                      fontSize: 10.5,
                      color: valueColor ?? textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm.copyWith(
                    fontSize: 10.5,
                    color: valueColor ?? textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ],
    );
  }
}

class _FarmInfoLine extends StatelessWidget {
  const _FarmInfoLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.textColor,
    required this.subColor,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color textColor;
  final Color subColor;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: AppColors.primary),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.labelSm.copyWith(fontSize: 11, color: subColor),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.labelSm.copyWith(
              fontSize: 11,
              color: valueColor ?? textColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
