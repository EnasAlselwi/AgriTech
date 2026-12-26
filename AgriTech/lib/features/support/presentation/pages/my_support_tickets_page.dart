import 'package:flutter/material.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/support_models.dart';
import '../../../../routes/app_routes.dart';
import '../../../../shared/dialogs/agritech_modals.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';
import 'support_ticket_details_page.dart';

class MySupportTicketsPage extends StatefulWidget {
  const MySupportTicketsPage({super.key});

  @override
  State<MySupportTicketsPage> createState() => _MySupportTicketsPageState();
}

class _MySupportTicketsPageState extends State<MySupportTicketsPage> {
  List<SupportTicketModel> _tickets = const [];
  String _selectedStatus = 'all';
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

  Future<void> _loadTickets() async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final fetched = await appState.supportApi.fetchMyTickets(
        status: _selectedStatus,
      );
      if (!mounted) return;
      setState(() {
        _tickets = fetched;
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
            ? 'تعذر تحميل تذاكر الدعم. يرجى التحقق من الاتصال والمحاولة مرة أخرى.'
            : 'Unable to load support tickets. Please check your connection and retry.';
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

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('my_support_tickets_page'),
        backgroundColor: bgColor,
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('new_support_ticket_fab'),
          backgroundColor: AppColors.primaryContainer,
          foregroundColor: Colors.white,
          onPressed: () async {
            await showAgriTechSupportSheet(context);
            if (mounted) {
              await _loadTickets();
            }
          },
          icon: const Icon(Icons.add),
          label: Text(isAr ? 'تذكرة جديدة' : 'New Ticket'),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'تذاكر الدعم الخاصة بي' : 'My Support Tickets',
              subtitle: isAr
                  ? 'تتبع طلباتك وردود فريق الدعم'
                  : 'Track your tickets and support replies',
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
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 90),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final status in ['all', ...SupportStatuses.all])
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 6),
                                child: ChoiceChip(
                                  key: Key('farmer_ticket_filter_$status'),
                                  label: Text(
                                    status == 'all'
                                        ? (isAr ? 'الكل' : 'All')
                                        : SupportStatuses.label(
                                            status,
                                            isAr: isAr,
                                          ),
                                  ),
                                  selected: _selectedStatus == status,
                                  selectedColor: AppColors.primaryContainer,
                                  labelStyle: AppTextStyles.labelSm.copyWith(
                                    color: _selectedStatus == status
                                        ? Colors.white
                                        : textColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) {
                                    setState(() => _selectedStatus = status);
                                    _loadTickets();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryContainer,
                            ),
                          ),
                        )
                      else if (_errorMessage != null)
                        Column(
                          children: [
                            const SizedBox(height: 36),
                            const Icon(
                              Icons.wifi_off_outlined,
                              size: 40,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMd.copyWith(
                                color: subColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadTickets,
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        )
                      else if (_tickets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.outlineVariant.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.support_agent_outlined,
                                size: 42,
                                color: AppColors.primaryContainer,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isAr
                                    ? 'لا توجد تذاكر دعم مطابقة حالياً.'
                                    : 'No matching support tickets yet.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodyMd.copyWith(
                                  color: subColor,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final ticket in _tickets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              key: Key('farmer_ticket_card_${ticket.id}'),
                              borderRadius: BorderRadius.circular(16),
                              onTap: () async {
                                await Navigator.of(context).pushNamed(
                                  AppRoutes.supportTicketDetails,
                                  arguments: SupportTicketDetailsArgs(
                                    ticketId: ticket.id,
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
                                    // Subject (user-generated — NEVER translated!)
                                    Text(
                                      ticket.subject,
                                      style: AppTextStyles.labelLg.copyWith(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 4,
                                      children: [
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
                                          _formatDate(ticket.createdAt),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                        if (ticket.repliesCount > 0)
                                          Text(
                                            isAr
                                                ? '${ticket.repliesCount} ردود'
                                                : '${ticket.repliesCount} replies',
                                            style: AppTextStyles.labelSm
                                                .copyWith(
                                                  color: AppColors.primary,
                                                  fontWeight: FontWeight.w600,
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
