import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/agritech_models.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 12 (`agritech_5` — My Products Management / `إدارة منتجاتي`).
/// Reproduces `design_reference/stitch_agritech_mobile_auth_redesign/agritech_5/screen.png`
/// and `code.html`.
class MyProductsPage extends StatefulWidget {
  const MyProductsPage({super.key});

  @override
  State<MyProductsPage> createState() => _MyProductsPageState();
}

class _MyProductsPageState extends State<MyProductsPage> {
  String _selectedFilter =
      AppStrings.tr('الكل'); // AppStrings.tr('الكل'), AppStrings.tr('منشور'), AppStrings.tr('بانتظار المراجعة'), AppStrings.tr('مسودة')

  List<ProductModel> _filteredProducts(List<ProductModel> all) {
    if (_selectedFilter == 'الكل') return all;
    return all.where((p) => p.status == _selectedFilter).toList();
  }

  Widget _buildProductImage(
    String pathOrUrl, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
  }) {
    final fallback = Container(
      width: width,
      height: height,
      color: AppColors.surfaceContainerHigh,
      alignment: Alignment.center,
      child: const Icon(
        Icons.coffee_outlined,
        color: AppColors.primaryContainer,
        size: 32,
      ),
    );
    final trimmed = pathOrUrl.trim();
    if (trimmed.isEmpty) return fallback;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    if (trimmed.startsWith('lib/assets/')) {
      return Image.asset(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    final file = File(trimmed);
    if (!file.existsSync()) return fallback;
    return Image.file(
      file,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  Future<void> _showImageLightbox(
    BuildContext context,
    String assetPath,
    String caption,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: AppStrings.of(context).textDirection,
          child: Dialog(
            backgroundColor: Colors.black.withValues(alpha: 0.92),
            insetPadding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          caption,
                          style: AppTextStyles.labelLg.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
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
                      child: _buildProductImage(assetPath, fit: BoxFit.contain),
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

  /// Product Details Bottom Sheet matching `agritech_5/code.html` lines 476-591.
  Future<void> _showProductDetailsSheet(
    BuildContext context,
    ProductModel product,
  ) async {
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

    final gallery = product.allImages.isNotEmpty
        ? product.allImages
        : const ['lib/assets/images/product_thumb_harazi.png'];
    int selectedImgIndex = 0;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final currentImage = gallery[selectedImgIndex];
            final maxHeight = MediaQuery.of(sheetContext).size.height * 0.88;

            return Directionality(
              textDirection: AppStrings.of(context).textDirection,
              child: ConstrainedBox(
                key: const Key('product_details_modal'),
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
                            width: 44,
                            height: 5,
                            decoration: BoxDecoration(
                              color: AppColors.outlineVariant.withValues(
                                alpha: 0.65,
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 12),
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
                                        color: const Color(0xFFEAF3EA),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.visibility_outlined,
                                        color: AppColors.primaryContainer,
                                        size: 19,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppStrings.tr('تفاصيل المنتج الزراعي'),
                                            style: AppTextStyles.headlineSm
                                                .copyWith(
                                                  color: textColor,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            AppStrings.tr('معلومات كاملة ومفصلة عن المحصول وحالته الحالية'),
                                            style: AppTextStyles.labelSm
                                                .copyWith(color: subColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const Key(
                                  'product_details_close_icon_button',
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
                              // 1. Main Image + Zoom + Status Pill
                              ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: SizedBox(
                                  height: 195,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _buildProductImage(
                                        currentImage,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        top: 10,
                                        left: 10,
                                        child: InkWell(
                                          onTap: () => _showImageLightbox(
                                            context,
                                            currentImage,
                                            product.name,
                                          ),
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.6,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.zoom_in,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 10,
                                        right: 10,
                                        child: _StatusPill(
                                          status: product.status,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Additional Images Thumbnails Strip
                              if (gallery.length > 1)
                                SizedBox(
                                  height: 60,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: gallery.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, idx) {
                                      final isSel = idx == selectedImgIndex;
                                      return GestureDetector(
                                        onTap: () {
                                          setSheetState(() {
                                            selectedImgIndex = idx;
                                          });
                                        },
                                        child: Container(
                                          width: 64,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: isSel
                                                  ? AppColors.primaryContainer
                                                  : AppColors.outlineVariant,
                                              width: isSel ? 2.2 : 1,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: _buildProductImage(
                                            gallery[idx],
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              const SizedBox(height: 14),

                              // 2. Title & Category Card
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cardLowBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            product.name,
                                            style: AppTextStyles.headlineSm
                                                .copyWith(
                                                  color: textColor,
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            AppStrings.tr(product.category),
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      product.description,
                                      style: AppTextStyles.bodySm.copyWith(
                                        color: subColor,
                                        height: 1.55,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),

                              // 3. Key Metrics Grid: Quantity & Price
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: cardLowBg,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.outlineVariant
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEAF3EA),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: const Icon(
                                              Icons.scale_outlined,
                                              color: AppColors.primaryContainer,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  AppStrings.tr('الكمية المتاحة'),
                                                  style: AppTextStyles.labelSm
                                                      .copyWith(
                                                        color: subColor,
                                                      ),
                                                ),
                                                Text(
                                                  '${product.quantity.toInt()} ${product.unit}',
                                                  style: AppTextStyles.labelLg
                                                      .copyWith(
                                                        color: textColor,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ],
                                            ),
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
                                        color: cardLowBg,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.outlineVariant
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEAF3EA),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: const Icon(
                                              Icons.payments_outlined,
                                              color: AppColors.primaryContainer,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  AppStrings.tr('السعر للوحدة'),
                                                  style: AppTextStyles.labelSm
                                                      .copyWith(
                                                        color: subColor,
                                                      ),
                                                ),
                                                Text(
                                                  '${product.price.toInt()} ${product.currency} / ${product.unit}',
                                                  style: AppTextStyles.labelLg
                                                      .copyWith(
                                                        color: AppColors
                                                            .primaryContainer,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // 4. Farm & Location Card
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cardLowBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEAF3EA),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.agriculture_outlined,
                                            color: AppColors.primaryContainer,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                AppStrings.tr('المزرعة الموردة'),
                                                style: AppTextStyles.labelSm
                                                    .copyWith(color: subColor),
                                              ),
                                              Text(
                                                product.farmName,
                                                style: AppTextStyles.labelMd
                                                    .copyWith(
                                                      color: textColor,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: bgColor,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.location_on_outlined,
                                            color: subColor,
                                            size: 18,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                AppStrings.tr('الموقع الجغرافي'),
                                                style: AppTextStyles.labelSm
                                                    .copyWith(color: subColor),
                                              ),
                                              Text(
                                                product.location,
                                                style: AppTextStyles.labelMd
                                                    .copyWith(
                                                      color: textColor,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          AppStrings.tr('حالة النشر:'),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                        _StatusPill(status: product.status),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          AppStrings.tr('تاريخ الإضافة:'),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                        Text(
                                          product.addedDate,
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: textColor,
                                            fontWeight: FontWeight.w700,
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
                      ),
                    ),

                    const Divider(height: 1),
                    // Sticky Bottom Action Buttons
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _showProductFormSheet(
                                  context,
                                  existingProduct: product,
                                );
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: Text(AppStrings.tr('تعديل المنتج')),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('product_details_close_button'),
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

  Future<void> _showReservationsSheet(
    BuildContext context,
    ProductModel product,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.tr('الحجوزات والمشتريات'),
                          style: AppTextStyles.headlineSm.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          AppStrings.tr('قائمة طلبات الشراء والحجز الواردة من المشترين'),
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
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
                const Divider(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          AppStrings.tr('المنتج المحدد: ${product.name}'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        AppStrings.tr('${product.reservations.length} طلبات نشطة'),
                        style: AppTextStyles.labelSm.copyWith(
                          color: AppColors.primaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (product.reservations.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      AppStrings.tr('لا توجد حجوزات واردة لهذا المنتج حالياً.'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMd.copyWith(color: subColor),
                    ),
                  )
                else
                  for (final res in product.reservations) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.onSurface
                            : AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    res.buyerName,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: textColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppStrings.tr('الكمية: ${res.quantityLabel}'),
                                    style: AppTextStyles.labelMd.copyWith(
                                      color: subColor,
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
                                  color: res.isConfirmed
                                      ? AppColors.primaryFixed
                                      : AppColors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  AppStrings.tr(res.status),
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: res.isConfirmed
                                        ? AppColors.primary
                                        : AppColors.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (res.orderDetailId != null &&
                              (res.rawStatus == 'pending' ||
                                  res.rawStatus == 'confirmed')) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (res.rawStatus == 'pending')
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        try {
                                          await AppStateScope.of(context)
                                              .updateFarmerReservationStatus(
                                                productId: product.id,
                                                orderDetailId:
                                                    res.orderDetailId!,
                                                newStatus: 'confirmed',
                                              );
                                          if (sheetContext.mounted) {
                                            Navigator.of(sheetContext).pop();
                                          }
                                        } on ApiException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(e.userMessageAr),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      child: Text(AppStrings.tr('تأكيد الحجز')),
                                    ),
                                  ),
                                if (res.rawStatus == 'confirmed')
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        try {
                                          await AppStateScope.of(context)
                                              .updateFarmerReservationStatus(
                                                productId: product.id,
                                                orderDetailId:
                                                    res.orderDetailId!,
                                                newStatus: 'completed',
                                              );
                                          if (sheetContext.mounted) {
                                            Navigator.of(sheetContext).pop();
                                          }
                                        } on ApiException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(e.userMessageAr),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      child: Text(AppStrings.tr('إتمام التسليم')),
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  onPressed: () async {
                                    try {
                                      await AppStateScope.of(context)
                                          .updateFarmerReservationStatus(
                                            productId: product.id,
                                            orderDetailId: res.orderDetailId!,
                                            newStatus: 'cancelled',
                                          );
                                      if (sheetContext.mounted) {
                                        Navigator.of(sheetContext).pop();
                                      }
                                    } on ApiException catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(e.userMessageAr),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  child: Text(AppStrings.tr('إلغاء')),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: 10),
                  ],
                const SizedBox(height: 6),
                ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(AppStrings.tr('إغلاق')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showProductFormSheet(
    BuildContext context, {
    ProductModel? existingProduct,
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

    final nameCtrl = TextEditingController(text: existingProduct?.name ?? '');
    final descCtrl = TextEditingController(
      text: existingProduct?.description ?? '',
    );
    final qtyCtrl = TextEditingController(
      text: existingProduct != null
          ? existingProduct.quantity.toInt().toString()
          : '',
    );
    final priceCtrl = TextEditingController(
      text: existingProduct != null
          ? existingProduct.price.toInt().toString()
          : '',
    );
    final locCtrl = TextEditingController(
      text: existingProduct?.location ??
          (appState.farms.isNotEmpty ? appState.farms.first.location : ''),
    );

    String selectedCategory = existingProduct?.category ?? 'بن مختص';
    String selectedUnit = existingProduct?.unit ?? 'كجم';
    String selectedCurrency = existingProduct?.currency ?? 'USD';
    if (selectedCurrency == r'$') selectedCurrency = 'USD';
    if (selectedCurrency == 'ر.ي') selectedCurrency = 'YER';
    final createClientEventId = existingProduct == null
        ? 'prod_${DateTime.now().microsecondsSinceEpoch}'
        : null;
    String selectedStatus = existingProduct?.status ?? 'منشور';
    String? selectedFarmId = appState.farms.isNotEmpty
        ? appState.farms
              .firstWhere(
                (f) => f.name == existingProduct?.farmName,
                orElse: () => appState.farms.first,
              )
              .id
        : null;
    String selectedFarm =
        existingProduct?.farmName ??
        (appState.farms.isNotEmpty ? appState.farms.first.name : '');
    String? pickedImagePath;
    bool isSaving = false;
    String? errorMsg;

    final categories = [
      'بن أخضر مجفف',
      'بن محمص',
      'بن مختص',
      'حبوب نيئة',
      'بن مطحون',
    ];
    final units = ['كجم', 'طن', 'كيس 60 كجم', 'صندوق', 'قطعة'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Directionality(
              textDirection: AppStrings.of(context).textDirection,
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                existingProduct == null
                                    ? AppStrings.tr('إضافة منتج جديد')
                                    : AppStrings.tr('تعديل بيانات المنتج'),
                                style: AppTextStyles.headlineSm.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                AppStrings.tr('أدخل تفاصيل المحصول أو المنتج لعرضه في المنصة'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: subColor,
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
                      const Divider(height: 20),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.onSurface
                              : AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primaryContainer.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (pickedImagePath != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(pickedImagePath!),
                                    height: 120,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                            else if (existingProduct?.imageUrl != null &&
                                existingProduct!.imageUrl!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: _buildProductImage(
                                    existingProduct.imageUrl!,
                                    height: 120,
                                    width: double.infinity,
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final picked = await ImagePicker()
                                          .pickImage(
                                            source: ImageSource.gallery,
                                            maxWidth: 1280,
                                            maxHeight: 1280,
                                            imageQuality: 75,
                                          );
                                      if (picked != null) {
                                        setSheetState(
                                          () => pickedImagePath = picked.path,
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                    ),
                                    label: Text(AppStrings.tr('صورة من المعرض')),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      final picked = await ImagePicker()
                                          .pickImage(
                                            source: ImageSource.camera,
                                            maxWidth: 1280,
                                            maxHeight: 1280,
                                            imageQuality: 75,
                                          );
                                      if (picked != null) {
                                        setSheetState(
                                          () => pickedImagePath = picked.path,
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 18,
                                    ),
                                    label: Text(AppStrings.tr('الكاميرا')),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (appState.farms.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          AppStrings.tr('المزرعة المصدرة *'),
                          style: AppTextStyles.labelMd.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: selectedFarmId,
                          items: appState.farms
                              .map(
                                (f) => DropdownMenuItem(
                                  value: f.id,
                                  child: Text(f.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              final f = appState.farms.firstWhere(
                                (e) => e.id == v,
                              );
                              setSheetState(() {
                                selectedFarmId = f.id;
                                selectedFarm = f.name;
                                if (locCtrl.text.trim().isEmpty) {
                                  locCtrl.text = f.location;
                                }
                              });
                            }
                          },
                        ),
                      ],
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('المنطقة الزراعية / الموقع *'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: locCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('مثال: حراز، صنعاء'),
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        AppStrings.tr('اسم المنتج *'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('مثال: بن حرازي مجفف طبيعي'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppStrings.tr('صنف المنتج أو نوع المحصول *'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: categories.map((cat) {
                          final sel = selectedCategory == cat;
                          return ChoiceChip(
                            label: Text(AppStrings.tr(cat)),
                            selected: sel,
                            selectedColor: AppColors.primaryContainer
                                .withValues(alpha: 0.16),
                            labelStyle: AppTextStyles.labelSm.copyWith(
                              color: sel
                                  ? AppColors.primaryContainer
                                  : textColor,
                              fontWeight: sel
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            onSelected: (_) {
                              setSheetState(() => selectedCategory = cat);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr('الكمية المتوفرة *'),
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: qtyCtrl,
                                  keyboardType: TextInputType.number,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppStrings.tr('السعر لكل وحدة *'),
                                  style: AppTextStyles.labelMd.copyWith(
                                    color: textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: priceCtrl,
                                  keyboardType: TextInputType.number,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: units.map((u) {
                          final sel = selectedUnit == u;
                          return ChoiceChip(
                            label: Text(AppStrings.tr(u)),
                            selected: sel,
                            onSelected: (_) {
                              setSheetState(() => selectedUnit = u);
                            },
                          );
                        }).toList(),
                      ),
                      SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            AppStrings.tr('العملة:'),
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ChoiceChip(
                            label: Text(AppStrings.tr('دولار (\$)')),
                            selected: selectedCurrency == 'USD',
                            onSelected: (_) {
                              setSheetState(() => selectedCurrency = 'USD');
                            },
                          ),
                          SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(AppStrings.tr('ريال يمني (YER)')),
                            selected: selectedCurrency == 'YER',
                            onSelected: (_) {
                              setSheetState(() => selectedCurrency = 'YER');
                            },
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      Text(
                        AppStrings.tr('وصف المنتج'),
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.tr('اكتب وصفاً موجزاً عن درجة الجودة والتحميص'),
                        ),
                      ),
                      SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: Text(AppStrings.tr('إرسال للمراجعة والنشر')),
                              selected: selectedStatus == 'منشور',
                              onSelected: (_) {
                                setSheetState(() => selectedStatus = 'منشور');
                              },
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: Text(AppStrings.tr('حفظ كمسودة')),
                              selected: selectedStatus == 'مسودة',
                              onSelected: (_) {
                                setSheetState(() => selectedStatus = 'مسودة');
                              },
                            ),
                          ),
                        ],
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
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      final name = nameCtrl.text.trim();
                                      final parsedQty = double.tryParse(
                                        qtyCtrl.text.trim(),
                                      );
                                      final parsedPrice = double.tryParse(
                                        priceCtrl.text.trim(),
                                      );
                                      if (name.isEmpty ||
                                          parsedQty == null ||
                                          parsedQty <= 0 ||
                                          parsedPrice == null ||
                                          parsedPrice <= 0) {
                                        setSheetState(() {
                                          errorMsg =
                                              AppStrings.tr('يرجى إدخال اسم المنتج والكمية والسعر بشكل صحيح');
                                        });
                                        return;
                                      }
                                      setSheetState(() {
                                        isSaving = true;
                                        errorMsg = null;
                                      });
                                      final model = ProductModel(
                                        id:
                                            existingProduct?.id ??
                                            'prod_${DateTime.now().millisecondsSinceEpoch}',
                                        name: name,
                                        category: selectedCategory,
                                        originBadge:
                                            locCtrl.text.trim().isNotEmpty
                                                ? locCtrl.text.trim()
                                                : AppStrings.tr('اليمن'),
                                        description: descCtrl.text.trim().isEmpty
                                            ? 'محصول بن يمني مختار بعناية.'
                                            : descCtrl.text.trim(),
                                        quantity: parsedQty,
                                        unit: selectedUnit,
                                        price: parsedPrice,
                                        currency: selectedCurrency,
                                        farmName: selectedFarm,
                                        location: locCtrl.text.trim(),
                                        addedDate:
                                            existingProduct?.addedDate ?? AppStrings.tr('اليوم'),
                                        status: selectedStatus,
                                        imageAsset:
                                            existingProduct?.imageAsset ??
                                            'lib/assets/images/product_thumb_harazi.png',
                                        galleryAssets:
                                            existingProduct?.galleryAssets ??
                                            const [
                                              'lib/assets/images/product_thumb_harazi.png',
                                            ],
                                        imageUrl: existingProduct?.imageUrl,
                                        galleryUrls:
                                            existingProduct?.galleryUrls ??
                                            const [],
                                        reservations:
                                            existingProduct?.reservations ??
                                            const [],
                                      );
                                      try {
                                        if (existingProduct == null) {
                                          await appState.addProduct(
                                            model,
                                            farmId: selectedFarmId,
                                            imagePath: pickedImagePath,
                                            clientEventId: createClientEventId,
                                          );
                                        } else {
                                          await appState.updateProduct(
                                            model.id,
                                            model,
                                            imagePath: pickedImagePath,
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
                                                existingProduct == null
                                                    ? AppStrings.tr('تم حفظ المنتج بنجاح وإرساله للمراجعة')
                                                    : AppStrings.tr('تم تحديث بيانات المنتج بنجاح'),
                                              ),
                                            ),
                                          );
                                        }
                                      } on ApiException catch (e) {
                                        if (e.serverMessage?.startsWith(
                                              'PRODUCT_SAVED_IMAGE_UPLOAD_FAILED',
                                            ) ==
                                            true) {
                                          if (sheetContext.mounted) {
                                            Navigator.of(sheetContext).pop();
                                          }
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(e.userMessageAr),
                                                backgroundColor:
                                                    AppColors.secondary,
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                          return;
                                        }
                                        if (context.mounted) {
                                          setSheetState(() {
                                            isSaving = false;
                                            errorMsg = e.userMessageAr;
                                          });
                                        }
                                      } catch (e) {
                                        debugPrint(
                                          'Product save failed: $e',
                                        );
                                        if (context.mounted) {
                                          setSheetState(() {
                                            isSaving = false;
                                            errorMsg =
                                                AppStrings.tr('تعذر حفظ المنتج، يرجى المحاولة مجدداً.');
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
                                existingProduct == null
                                    ? AppStrings.tr('حفظ المنتج')
                                    : AppStrings.tr('حفظ التعديلات'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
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

    final allProducts = appState.products;
    final publishedCount = allProducts.where((p) => p.status == 'منشور').length;
    final reviewCount = allProducts
        .where((p) => p.status == 'بانتظار المراجعة')
        .length;
    final draftCount = allProducts.where((p) => p.status == 'مسودة').length;
    final totalReservations = allProducts.fold<int>(
      0,
      (sum, p) => sum + p.reservations.length,
    );
    final visibleProducts = _filteredProducts(allProducts);

    final filterTabs = [
      (AppStrings.tr('الكل'), allProducts.length),
      (AppStrings.tr('منشور'), publishedCount),
      (AppStrings.tr('بانتظار المراجعة'), reviewCount),
      (AppStrings.tr('مسودة'), draftCount),
    ];

    return Directionality(
      textDirection: AppStrings.of(context).textDirection,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Column(
          children: [
            AgriTechInternalHeader(
              title: AppStrings.tr('إدارة منتجاتي'),
              subtitle:
                  AppStrings.tr('أضف منتجاتك وتابع المنتجات المنشورة والطلبات والحجوزات.'),
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Product Stats Card (`إحصائيات المنتجات`)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Text(
                              AppStrings.tr('إحصائيات المنتجات'),
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryFixed,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                AppStrings.tr('محدّث تلقائيًا'),
                                style: AppTextStyles.labelSm.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _ProductStatBox(
                                value: '${allProducts.length}',
                                label: AppStrings.tr('إجمالي المنتجات'),
                                isDark: isDark,
                                textColor: textColor,
                                subColor: subColor,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: _ProductStatBox(
                                value: '$publishedCount',
                                label: AppStrings.tr('المنتجات المنشورة'),
                                isDark: isDark,
                                textColor: AppColors.primaryContainer,
                                subColor: subColor,
                              ),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: _ProductStatBox(
                                value: '$totalReservations',
                                label: AppStrings.tr('الطلبات الجديدة'),
                                isDark: isDark,
                                textColor: AppColors.secondary,
                                subColor: subColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Primary CTA Button: `إضافة منتج جديد`
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () => _showProductFormSheet(context),
                    icon: const Icon(Icons.add_box_outlined, size: 22),
                    label: Text(
                      AppStrings.tr('إضافة منتج جديد'),
                      style: AppTextStyles.labelLg.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Section Header Row: `منتجاتي` + count badge + `معاينة الحالة الفارغة`
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              AppStrings.tr('منتجاتي'),
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.headlineSm.copyWith(
                                color: textColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              AppStrings.tr('${allProducts.length} منتجات'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.primaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // 4. Filter Chips (`الكل (3)`, `منشور (2)`, `بانتظار المراجعة (1)`, `مسودة (0)`)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: filterTabs.map((tab) {
                        final isSelected = _selectedFilter == tab.$1;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              setState(() {
                                _selectedFilter = tab.$1;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primaryContainer
                                    : cardBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primaryContainer
                                      : AppColors.outlineVariant.withValues(
                                          alpha: 0.5,
                                        ),
                                ),
                              ),
                              child: Text(
                                '${tab.$1} (${tab.$2})',
                                style: AppTextStyles.labelMd.copyWith(
                                  color: isSelected ? Colors.white : textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  SizedBox(height: 14),

                  // 5. Products List or Empty State
                  if (visibleProducts.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer.withValues(
                                alpha: 0.1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.primaryContainer,
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.tr('لا توجد منتجات مضافة حالياً'),
                            style: AppTextStyles.headlineSm.copyWith(
                              color: textColor,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.tr('ابدأ بإضافة منتجات مزرعتك من البن والمحاصيل لعرضها ومتابعة الطلبات والحجوزات الواردة عليها.'),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _showProductFormSheet(context),
                            icon: const Icon(Icons.add),
                            label: Text(AppStrings.tr('إضافة أول منتج')),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final prod in visibleProducts) ...[
                      _ProductCard(
                        product: prod,
                        cardBg: cardBg,
                        textColor: textColor,
                        subColor: subColor,
                        isDark: isDark,
                        imageBuilder: (p, {fit = BoxFit.cover, width, height}) =>
                            _buildProductImage(
                              p,
                              fit: fit,
                              width: width,
                              height: height,
                            ),
                        onDetails: () =>
                            _showProductDetailsSheet(context, prod),
                        onEdit: () => _showProductFormSheet(
                          context,
                          existingProduct: prod,
                        ),
                        onDelete: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (dCtx) => Directionality(
                              textDirection: AppStrings.of(context).textDirection,
                              child: AlertDialog(
                                title: Text(AppStrings.tr('حذف المنتج')),
                                content: Text(AppStrings.tr('هل تريد حذف "${prod.name}"؟')),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dCtx).pop(false),
                                    child: Text(AppStrings.tr('إلغاء')),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.error,
                                    ),
                                    onPressed: () => Navigator.of(dCtx).pop(true),
                                    child: Text(AppStrings.tr('حذف')),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (ok != true) return;
                          try {
                            await appState.deleteProduct(prod.id);
                          } on ApiException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.userMessageAr)),
                              );
                            }
                          }
                        },
                        onReservations: () =>
                            _showReservationsSheet(context, prod),
                      ),
                      const SizedBox(height: 14),
                    ],
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.home,
        ),
      ),
    );
  }
}

class _ProductStatBox extends StatelessWidget {
  const _ProductStatBox({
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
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
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final isPublished = status == 'منشور';
    final isPending = status == 'بانتظار المراجعة';

    final bg = isPublished
        ? AppColors.primaryFixed
        : (isPending
              ? AppColors.secondaryContainer
              : AppColors.surfaceContainerHigh);
    final fg = isPublished
        ? AppColors.primary
        : (isPending ? AppColors.secondary : AppColors.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        AppStrings.tr(status),
        style: AppTextStyles.labelSm.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.cardBg,
    required this.textColor,
    required this.subColor,
    required this.isDark,
    required this.imageBuilder,
    required this.onDetails,
    required this.onEdit,
    required this.onDelete,
    required this.onReservations,
  });

  final ProductModel product;
  final Color cardBg;
  final Color textColor;
  final Color subColor;
  final bool isDark;
  final Widget Function(
    String pathOrUrl, {
    BoxFit fit,
    double? width,
    double? height,
  }) imageBuilder;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReservations;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Right Thumbnail with Origin Badge (`حرازي` / `مطري` / `يافعي`)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 82,
                      height: 82,
                      child: (product.imageUrl?.isNotEmpty == true ||
                              product.imageAsset != null)
                          ? imageBuilder(
                              product.imageUrl?.isNotEmpty == true
                                  ? product.imageUrl!
                                  : product.imageAsset!,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: isDark
                                  ? AppColors.onSurface
                                  : AppColors.surfaceContainerHigh,
                              child: const Icon(
                                Icons.coffee_outlined,
                                color: AppColors.primaryContainer,
                                size: 32,
                              ),
                            ),
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    right: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        product.originBadge,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.labelSm.copyWith(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),

              // Center/Left Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          product.name,
                          style: AppTextStyles.labelLg.copyWith(
                            color: textColor,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        _StatusPill(status: product.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm.copyWith(color: subColor),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.inverseSurface
                            : AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            AppStrings.tr('الكمية: ${product.quantity.toInt()} ${product.unit}'),
                            style: AppTextStyles.labelSm.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            AppStrings.tr('السعر: ${product.price.toInt()} ${product.currency} / ${product.unit}'),
                            style: AppTextStyles.labelSm.copyWith(
                              color: AppColors.primaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action Row: `عرض التفاصيل ←` | `تعديل` | `الحجوزات (X)`
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  key: Key('product_view_details_${product.id}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryContainer,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(38),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onDetails,
                  child: Text(
                    AppStrings.tr('عرض التفاصيل ←'),
                    style: AppTextStyles.labelSm.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    minimumSize: const Size.fromHeight(38),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    side: BorderSide(
                      color: AppColors.outlineVariant.withValues(alpha: 0.6),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onEdit,
                  child: Text(
                    AppStrings.tr('تعديل'),
                    style: AppTextStyles.labelSm.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryContainer,
                    minimumSize: const Size.fromHeight(38),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    side: BorderSide(
                      color: AppColors.primaryContainer.withValues(alpha: 0.45),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onReservations,
                  icon: const Icon(Icons.bookmark_border, size: 15),
                  label: Text(
                    AppStrings.tr('الحجوزات (${product.reservations.length})'),
                    style: AppTextStyles.labelSm.copyWith(
                      color: AppColors.primaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 6),
              SizedBox(
                width: 38,
                height: 38,
                child: IconButton(
                  onPressed: onDelete,
                  tooltip: AppStrings.tr('حذف المنتج'),
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: BorderSide(
                      color: Colors.redAccent.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
