import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/support_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/widgets/admin_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import '../../../support/presentation/pages/support_ticket_details_page.dart';

class AdminSupportTicketsPage extends StatefulWidget {
  const AdminSupportTicketsPage({super.key});

  @override
  State<AdminSupportTicketsPage> createState() =>
      _AdminSupportTicketsPageState();
}

class _AdminSupportTicketsPageState extends State<AdminSupportTicketsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  SupportAdminListResult? _result;
  String _selectedStatus = 'all';
  String _selectedCategory = 'all';
  bool _isLoading = true;
  String? _errorMessage;
  bool _loadedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedOnce) {
      _loadedOnce = true;
      _loadTickets();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final fetched = await appState.supportApi.fetchAdminTickets(
        status: _selectedStatus,
        category: _selectedCategory,
        search: _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _result = fetched;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.localizedMessage(appState.isArabic);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = appState.isArabic
            ? 'تعذر تحميل تذاكر الدعم. يرجى المحاولة مرة أخرى.'
            : 'Unable to load support tickets. Please retry.';
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isAr = strings.isAr;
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
    final tickets = _result?.tickets ?? const <SupportTicketModel>[];

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('admin_support_tickets_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AdminBottomNavigation(
          currentTab: AdminNavTab.home,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'إدارة تذاكر الدعم' : 'Support Tickets Management',
              subtitle: isAr
                  ? 'مراجعة الطلبات والرد على المزارعين وتحديث الحالات'
                  : 'Review requests, reply to farmers, and update statuses',
              showBackButton: true,
            ),
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.onSurface
                      : AppColors.surfaceContainerLowest,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: RefreshIndicator(
                  onRefresh: _loadTickets,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 6 Status KPI Cards
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final st in SupportStatuses.all)
                            SizedBox(
                              width: 108,
                              child: InkWell(
                                key: Key('admin_support_kpi_$st'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  setState(
                                    () => _selectedStatus =
                                        _selectedStatus == st ? 'all' : st,
                                  );
                                  _loadTickets();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedStatus == st
                                        ? SupportStatuses.badgeBg(st)
                                        : cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _selectedStatus == st
                                          ? SupportStatuses.badgeFg(st)
                                          : AppColors.outlineVariant.withValues(
                                              alpha: 0.4,
                                            ),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        '${_result?.countOf(st) ?? 0}',
                                        style: AppTextStyles.headlineSm
                                            .copyWith(
                                              color: SupportStatuses.badgeFg(st),
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        SupportStatuses.label(st, isAr: isAr),
                                        maxLines: 2,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.labelSm.copyWith(
                                          fontSize: 10.5,
                                          color: textColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Search + Category Filter
                      TextField(
                        key: const Key('admin_support_search_field'),
                        controller: _searchCtrl,
                        onSubmitted: (_) => _loadTickets(),
                        decoration: InputDecoration(
                          hintText: isAr
                              ? 'ابحث برقم التذكرة أو العنوان...'
                              : 'Search by ticket number or subject...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.arrow_forward, size: 18),
                            onPressed: _loadTickets,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: const Key('admin_support_category_filter'),
                        value: _selectedCategory,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'تصفية حسب الفئة'
                              : 'Filter by category',
                        ),
                        items: [
                          DropdownMenuItem<String>(
                            value: 'all',
                            child: Text(isAr ? 'جميع الفئات' : 'All categories'),
                          ),
                          ...SupportCategories.primary.map(
                            (cat) => DropdownMenuItem<String>(
                              value: cat,
                              child: Text(
                                SupportCategories.label(cat, isAr: isAr),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedCategory = val);
                            _loadTickets();
                          }
                        },
                      ),
                      const SizedBox(height: 14),

                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryContainer,
                            ),
                          ),
                        )
                      else if (_errorMessage != null)
                        Column(
                          children: [
                            const SizedBox(height: 28),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMd.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: _loadTickets,
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        )
                      else if (tickets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            isAr
                                ? 'لا توجد تذاكر مطابقة لخيارات البحث.'
                                : 'No tickets match your current filters.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: subColor,
                            ),
                          ),
                        )
                      else
                        for (final ticket in tickets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              key: Key('admin_ticket_card_${ticket.id}'),
                              borderRadius: BorderRadius.circular(16),
                              onTap: () async {
                                await Navigator.of(context).pushNamed(
                                  AppRoutes.supportTicketDetails,
                                  arguments: SupportTicketDetailsArgs(
                                    ticketId: ticket.id,
                                    isAdmin: true,
                                  ),
                                );
                                if (mounted) await _loadTickets();
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.4,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            ticket.ticketNumber,
                                            style: AppTextStyles.labelMd
                                                .copyWith(
                                                  color: AppColors.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: SupportStatuses.badgeBg(
                                              ticket.status,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            SupportStatuses.label(
                                              ticket.status,
                                              isAr: isAr,
                                            ),
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color:
                                                      SupportStatuses.badgeFg(
                                                        ticket.status,
                                                      ),
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      ticket.subject,
                                      style: AppTextStyles.labelLg.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 4,
                                      children: [
                                        if (ticket.owner != null)
                                          Text(
                                            ticket.owner!.fullName,
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color: textColor,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        Text(
                                          SupportCategories.label(
                                            ticket.category,
                                            isAr: isAr,
                                          ),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                        Text(
                                          ticket.preferredContact == 'phone'
                                              ? (isAr ? 'هاتف' : 'Phone')
                                              : (isAr ? 'بريد' : 'Email'),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        Text(
                                          _formatDate(ticket.createdAt),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
