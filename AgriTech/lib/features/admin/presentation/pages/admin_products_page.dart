import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/admin_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../../core/localization/app_strings.dart';

/// Admin Screen 9: Platform and Product Management (`إدارة المنصة والمنتجات`).
/// Faithful implementation of `design_reference/stitch_agritech_admin/.../agritech_3/code.html`.
/// Enforces Section 8 Product Management Logic: Farmers create and submit products;
/// Admin only reviews, approves, rejects, suspends publication, or removes products.
class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key});

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  String _selectedFilter = 'all'; // 'all' | 'approved' | 'pending' | 'rejected'
  bool _sortNewestFirst = true;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppStateScope.of(context).refreshAdminProducts();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    var filteredProducts = appState.adminProducts.where((p) {
      if (_selectedFilter != 'all' && p.reviewStatus != _selectedFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        return p.name.toLowerCase().contains(query) ||
            p.farmName.toLowerCase().contains(query) ||
            p.farmerName.toLowerCase().contains(query) ||
            p.code.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    if (!_sortNewestFirst) {
      filteredProducts = filteredProducts.reversed.toList();
    }

    final pendingDelta = appState.adminProducts
        .where((p) => p.reviewStatus == 'pending')
        .length;
    final approvedDelta = appState.adminProducts
        .where((p) => p.reviewStatus == 'approved')
        .length;
    final rejectedDelta = appState.adminProducts
        .where((p) => p.reviewStatus == 'rejected')
        .length;

    final totalDisplay = appState.adminProducts.length;
    final approvedDisplay = approvedDelta;
    final pendingDisplay = pendingDelta;
    final rejectedDisplay = rejectedDelta;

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
              title: AppStrings.tr('إدارة المنصة والمنتجات'),
              subtitle:
                  AppStrings.tr('مراجعة وإدارة المنتجات المنشورة من المزارعين في المنصة.'),
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
              onRefresh: () => appState.refreshAdminProducts(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (appState.isLoadingAdminProducts) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: const LinearProgressIndicator(minHeight: 3),
                    ),
                    SizedBox(height: 10),
                  ],
                  if (appState.adminProductsError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorSoftBackground,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 18,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              appState.adminProductsError!,
                              style: AppTextStyles.labelSm.copyWith(
                                color: AppColors.errorDarkText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => appState.refreshAdminProducts(),
                            child: Text(AppStrings.tr('إعادة')),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 10),
                  ],
                  // 1. Summary Card (`ملخص المنتجات`)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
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
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppStrings.tr('ملخص المنتجات'),
                                  style: AppTextStyles.headlineSm.copyWith(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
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
                                color: AppColors.badgeSoftGreen,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                AppStrings.tr('محدث الآن'),
                                style: AppTextStyles.labelSm.copyWith(
                                  fontSize: 10.5,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _ProductMetricCol(
                                  icon: Icons.view_in_ar_outlined,
                                  color: AppColors.primary,
                                  value: '$totalDisplay',
                                  label: AppStrings.tr('إجمالي المنتجات'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ProductMetricCol(
                                  icon: Icons.check_circle,
                                  color: const Color(0xFF22874E),
                                  value: '$approvedDisplay',
                                  label: AppStrings.tr('معتمدة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ProductMetricCol(
                                  icon: Icons.access_time_rounded,
                                  color: const Color(0xFFDF6800),
                                  value: '$pendingDisplay',
                                  label: AppStrings.tr('بانتظار المراجعة'),
                                  subColor: subColor,
                                ),
                              ),
                              VerticalDivider(color: borderColor, width: 1),
                              Expanded(
                                child: _ProductMetricCol(
                                  icon: Icons.cancel,
                                  color: const Color(0xFFCB2020),
                                  value: '$rejectedDisplay',
                                  label: AppStrings.tr('مرفوضة'),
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

                  // 2. Action Banner Button (`قائمة المنتجات`) — filters/displays products
                  // Note: No Admin "Create Product" feature exists per Section 8 rules.
                  InkWell(
                    key: const Key('admin_products_list_banner_btn'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _selectedFilter = 'all';
                        _searchCtrl.clear();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.view_in_ar_outlined,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    AppStrings.tr('قائمة المنتجات المرسلة من المزارعين'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelLg.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 3. Search Bar
                  TextField(
                    key: const Key('admin_products_search_field'),
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('ابحث عن منتج أو اسم المزارع...'),
                      prefixIcon: Icon(Icons.search, size: 18),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),

                  SizedBox(height: 12),

                  // 4. Filter Chips (`الكل`, `معتمد`, `بانتظار`, `مرفوض`, `الأحدث`)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChipBtn(
                          key: const Key('admin_products_filter_all'),
                          label: AppStrings.tr('الكل'),
                          selected: _selectedFilter == 'all',
                          activeBg: AppColors.primaryContainer,
                          activeFg: Colors.white,
                          inactiveBg: cardBg,
                          inactiveFg: textColor,
                          onTap: () => setState(() => _selectedFilter = 'all'),
                        ),
                        SizedBox(width: 6),
                        _FilterChipBtn(
                          key: const Key('admin_products_filter_approved'),
                          label: AppStrings.tr('معتمد'),
                          selected: _selectedFilter == 'approved',
                          activeBg: AppColors.primaryContainer,
                          activeFg: Colors.white,
                          inactiveBg: const Color(0xFFEEF7EA),
                          inactiveFg: const Color(0xFF22874E),
                          onTap: () =>
                              setState(() => _selectedFilter = 'approved'),
                        ),
                        SizedBox(width: 6),
                        _FilterChipBtn(
                          key: const Key('admin_products_filter_pending'),
                          label: AppStrings.tr('بانتظار'),
                          selected: _selectedFilter == 'pending',
                          activeBg: AppColors.primaryContainer,
                          activeFg: Colors.white,
                          inactiveBg: const Color(0xFFFFF5EA),
                          inactiveFg: const Color(0xFFDC6C07),
                          onTap: () =>
                              setState(() => _selectedFilter = 'pending'),
                        ),
                        SizedBox(width: 6),
                        _FilterChipBtn(
                          key: const Key('admin_products_filter_rejected'),
                          label: AppStrings.tr('مرفوض'),
                          selected: _selectedFilter == 'rejected',
                          activeBg: AppColors.primaryContainer,
                          activeFg: Colors.white,
                          inactiveBg: const Color(0xFFFEEFEF),
                          inactiveFg: const Color(0xFFC92A2A),
                          onTap: () =>
                              setState(() => _selectedFilter = 'rejected'),
                        ),
                        SizedBox(width: 6),
                        _FilterChipBtn(
                          key: const Key('admin_products_filter_suspended'),
                          label: AppStrings.tr('موقوف'),
                          selected: _selectedFilter == 'suspended',
                          activeBg: AppColors.primaryContainer,
                          activeFg: Colors.white,
                          inactiveBg: const Color(0xFFF3F4F6),
                          inactiveFg: const Color(0xFF4B5563),
                          onTap: () =>
                              setState(() => _selectedFilter = 'suspended'),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(
                            () => _sortNewestFirst = !_sortNewestFirst,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 13,
                                  color: subColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _sortNewestFirst ? AppStrings.tr('الأحدث') : AppStrings.tr('الأقدم'),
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
                  ),

                  const SizedBox(height: 14),

                  // 5. Section Title with Counter
                  Row(
                    children: [
                      const Icon(
                        Icons.view_in_ar_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppStrings.tr('قائمة المنتجات ($totalDisplay)'),
                        style: AppTextStyles.labelLg.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 6. Products List
                  if (filteredProducts.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        AppStrings.tr('لا توجد منتجات مطابقة للتصفية الحالية.'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMd.copyWith(color: subColor),
                      ),
                    )
                  else
                    ...filteredProducts.map(
                      (product) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AdminProductCard(
                          product: product,
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textColor: textColor,
                          subColor: subColor,
                          onViewDetails: () {
                            appState.selectAdminProduct(product.id);
                            Navigator.of(
                              context,
                            ).pushNamed(AppRoutes.adminProductDetails);
                          },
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

class _ProductMetricCol extends StatelessWidget {
  const _ProductMetricCol({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.subColor,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.headlineSm.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelSm.copyWith(
            fontSize: 10,
            color: subColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    super.key,
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    required this.inactiveBg,
    required this.inactiveFg,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final Color inactiveBg;
  final Color inactiveFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSm.copyWith(
            color: selected ? activeFg : inactiveFg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _AdminProductCard extends StatelessWidget {
  const _AdminProductCard({
    required this.product,
    required this.cardBg,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
    required this.onViewDetails,
  });

  final AdminProductItemModel product;
  final Color cardBg;
  final Color borderColor;
  final Color textColor;
  final Color subColor;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final Color badgeBg;
    final Color badgeFg;
    final IconData badgeIcon;

    switch (product.reviewStatus) {
      case 'approved':
        badgeBg = const Color(0xFFEEF7EA);
        badgeFg = const Color(0xFF22874E);
        badgeIcon = Icons.check;
      case 'pending':
        badgeBg = const Color(0xFFFFF3E5);
        badgeFg = const Color(0xFFD96700);
        badgeIcon = Icons.access_time;
      case 'suspended':
        badgeBg = const Color(0xFFF3F4F6);
        badgeFg = const Color(0xFF4B5563);
        badgeIcon = Icons.pause_circle_outline;
      case 'rejected':
      default:
        badgeBg = const Color(0xFFFEEFEF);
        badgeFg = const Color(0xFFC92A2A);
        badgeIcon = Icons.close;
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // Col 1 (Right in RTL): Product Image (network first with local fallback)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: (product.imageUrl != null &&
                    product.imageUrl!.trim().isNotEmpty)
                ? Image.network(
                    product.imageUrl!,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Image.asset(
                      product.imageAsset,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  )
                : Image.asset(
                    product.imageAsset,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  ),
          ),
          const SizedBox(width: 10),
          // Col 2: Name & Short Description
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        product.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelMd.copyWith(
                          color: textColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.eco, size: 14, color: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  product.shortDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm.copyWith(
                    fontSize: 10,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Col 3: Product Code, Date, Farm Name
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '#${product.id}',
                    style: AppTextStyles.labelSm.copyWith(
                      fontSize: 10.5,
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    product.addedDate,
                    style: AppTextStyles.labelSm.copyWith(
                      fontSize: 9.5,
                      color: subColor,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  product.farmName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm.copyWith(
                    fontSize: 10,
                    color: subColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Col 4 (Left in RTL): Status Badge & View Details Button
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 11, color: badgeFg),
                    const SizedBox(width: 3),
                    Text(
                      product.reviewStatusLabelAr,
                      style: AppTextStyles.labelSm.copyWith(
                        fontSize: 9.5,
                        color: badgeFg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              InkWell(
                key: Key('admin_product_details_btn_${product.id}'),
                onTap: onViewDetails,
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppStrings.tr('عرض التفاصيل'),
                        style: AppTextStyles.labelSm.copyWith(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
