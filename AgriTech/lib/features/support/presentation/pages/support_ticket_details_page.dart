import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/support_models.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

class SupportTicketDetailsArgs {
  const SupportTicketDetailsArgs({
    required this.ticketId,
    this.isAdmin = false,
  });

  final int ticketId;
  final bool isAdmin;
}

class SupportTicketDetailsPage extends StatefulWidget {
  const SupportTicketDetailsPage({
    super.key,
    required this.ticketId,
    this.isAdmin = false,
  });

  final int ticketId;
  final bool isAdmin;

  @override
  State<SupportTicketDetailsPage> createState() =>
      _SupportTicketDetailsPageState();
}

class _SupportTicketDetailsPageState extends State<SupportTicketDetailsPage> {
  final TextEditingController _replyCtrl = TextEditingController();
  SupportTicketModel? _ticket;
  List<SupportStaffMemberModel> _staff = const [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isUpdatingStatus = false;
  bool _isAssigning = false;
  bool _requestMoreInfo = false;
  String? _errorMessage;
  String? _replyError;
  String _pendingReplyEventId = const Uuid().v4();
  bool _loadedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedOnce) {
      _loadedOnce = true;
      _loadTicket();
    }
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTicket() async {
    final appState = AppStateScope.of(context);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final fetched = await appState.supportApi.fetchTicketDetails(
        widget.ticketId,
        isAdmin: widget.isAdmin,
      );
      List<SupportStaffMemberModel> staff = const [];
      if (widget.isAdmin) {
        try {
          staff = await appState.supportApi.fetchAdminStaff();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _ticket = fetched;
        _staff = staff;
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
            ? 'تعذر تحميل تفاصيل التذكرة. يرجى التحقق من الاتصال والمحاولة مرة أخرى.'
            : 'Unable to load ticket details. Please check your connection and try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _sendReply() async {
    if (_isSending) return;
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final msg = _replyCtrl.text.trim();
    if (msg.isEmpty) {
      setState(() {
        _replyError = isAr
            ? 'يرجى كتابة نص الرد قبل الإرسال.'
            : 'Please enter a reply message before sending.';
      });
      return;
    }

    setState(() {
      _isSending = true;
      _replyError = null;
    });
    try {
      final result = await appState.supportApi.sendReply(
        ticketId: widget.ticketId,
        message: msg,
        clientEventId: _pendingReplyEventId,
        isAdmin: widget.isAdmin,
        requestMoreInfo: widget.isAdmin && _requestMoreInfo,
      );
      if (!mounted) return;
      _replyCtrl.clear();
      _pendingReplyEventId = const Uuid().v4();
      _requestMoreInfo = false;
      await _loadTicket();
      if (!mounted) return;
      final emailNote = _emailStatusBannerText(result.emailStatus, isAr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            emailNote != null
                ? '${isAr ? 'تم إرسال الرد بنجاح.' : 'Reply sent successfully.'} $emailNote'
                : (isAr ? 'تم إرسال الرد بنجاح.' : 'Reply sent successfully.'),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _replyError = e.localizedMessage(isAr);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _replyError = isAr
            ? 'تعذر إرسال الرد حالياً. يرجى المحاولة مجدداً.'
            : 'Unable to send reply right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    if (_isUpdatingStatus || _ticket == null || _ticket!.status == newStatus) {
      return;
    }
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    setState(() => _isUpdatingStatus = true);
    try {
      final updated = await appState.supportApi.updateTicketStatus(
        ticketId: widget.ticketId,
        status: newStatus,
      );
      if (!mounted) return;
      setState(() => _ticket = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم تحديث حالة التذكرة إلى ${SupportStatuses.label(newStatus, isAr: true)}.'
                : 'Ticket status updated to ${SupportStatuses.label(newStatus, isAr: false)}.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.localizedMessage(isAr))),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _assignStaff(int? staffId) async {
    if (_isAssigning || _ticket == null) return;
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    setState(() => _isAssigning = true);
    try {
      final updated = await appState.supportApi.assignTicket(
        ticketId: widget.ticketId,
        assignedTo: staffId,
      );
      if (!mounted) return;
      setState(() => _ticket = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم تحديث مسؤول التذكرة بنجاح.'
                : 'Ticket assignment updated.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.localizedMessage(isAr))),
      );
    } finally {
      if (mounted) setState(() => _isAssigning = false);
    }
  }

  String? _emailStatusBannerText(String? status, bool isAr) {
    return switch (status) {
      'sent' =>
        isAr ? 'تم إرسال إشعار بالبريد الإلكتروني.' : 'Email notification sent.',
      'queued' =>
        isAr ? 'تمت جدولة إشعار البريد الإلكتروني.' : 'Email notification queued.',
      'not_configured' => isAr
          ? 'تنبيه: خدمة SMTP غير مُعدّة حالياً، ولم يُرسل بريد إلكتروني فعلي.'
          : 'Note: SMTP is not configured; no real email was sent.',
      'failed' => isAr
          ? 'تعذر إرسال البريد الإلكتروني، لكن تم حفظ الرد داخل التطبيق.'
          : 'Email delivery failed, but your in-app reply was saved.',
      _ => null,
    };
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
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
    final ticket = _ticket;

    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('support_ticket_details_page'),
        backgroundColor: bgColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'تفاصيل التذكرة' : 'Ticket Details',
              subtitle: ticket?.ticketNumber ??
                  (isAr ? 'متابعة المحادثة مع الدعم' : 'Conversation history'),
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
                  onRefresh: _loadTicket,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 64),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryContainer,
                            ),
                          ),
                        )
                      : _errorMessage != null || ticket == null
                      ? Column(
                          children: [
                            const SizedBox(height: 40),
                            const Icon(
                              Icons.error_outline,
                              color: AppColors.error,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage ??
                                  (isAr
                                      ? 'التذكرة غير موجودة.'
                                      : 'Ticket not found.'),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMd.copyWith(
                                color: subColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: _loadTicket,
                              child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Summary Card
                            Container(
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
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          ticket.ticketNumber,
                                          style: AppTextStyles.labelLg.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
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
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: SupportStatuses.badgeFg(
                                              ticket.status,
                                            ),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // Subject (user-generated — NEVER translated!)
                                  Text(
                                    ticket.subject,
                                    style: AppTextStyles.headlineSm.copyWith(
                                      color: textColor,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 4,
                                    children: [
                                      _MetaChip(
                                        icon: Icons.category_outlined,
                                        text: SupportCategories.label(
                                          ticket.category,
                                          isAr: isAr,
                                        ),
                                        subColor: subColor,
                                      ),
                                      _MetaChip(
                                        icon: ticket.preferredContact == 'phone'
                                            ? Icons.phone_outlined
                                            : Icons.email_outlined,
                                        text: ticket.preferredContact == 'phone'
                                            ? (isAr ? 'الهاتف' : 'Phone')
                                            : (isAr ? 'البريد الإلكتروني' : 'Email'),
                                        subColor: subColor,
                                      ),
                                      _MetaChip(
                                        icon: Icons.schedule,
                                        text: _formatDate(ticket.createdAt),
                                        subColor: subColor,
                                      ),
                                    ],
                                  ),
                                  if (ticket.resolvedAt != null) ...[
                                    const SizedBox(height: 4),
                                    _MetaChip(
                                      icon: Icons.check_circle_outline,
                                      text:
                                          '${isAr ? 'تاريخ الحل' : 'Resolved'}: ${_formatDate(ticket.resolvedAt)}',
                                      subColor: const Color(0xFF166534),
                                    ),
                                  ],
                                  const Divider(height: 20),
                                  // Original description (user-generated — NEVER translated!)
                                  Text(
                                    ticket.description,
                                    style: AppTextStyles.bodyMd.copyWith(
                                      color: textColor,
                                      height: 1.55,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Admin Controls & Contact Info
                            if (widget.isAdmin) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.onSurface
                                      : const Color(0xFFF3F7F2),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.primaryContainer
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'معلومات التواصل وإدارة التذكرة'
                                          : 'Contact Info & Ticket Management',
                                      style: AppTextStyles.labelLg.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (ticket.owner != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        '${isAr ? 'المستخدم' : 'User'}: ${ticket.owner!.fullName} (${ticket.owner!.role})',
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: textColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${isAr ? 'البريد' : 'Email'}: ${ticket.owner!.email}',
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                      Text(
                                        '${isAr ? 'الهاتف' : 'Phone'}: ${ticket.owner!.phone?.isNotEmpty == true ? ticket.owner!.phone : (isAr ? 'غير مسجل' : 'Not provided')}',
                                        style: AppTextStyles.bodySm.copyWith(
                                          color: subColor,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFFBEB),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: const Color(0xFFFDE68A),
                                          ),
                                        ),
                                        child: Text(
                                          ticket.preferredContact == 'phone'
                                              ? (isAr
                                                    ? 'لا يوجد مزود SMS أو WhatsApp مُعدّ. يرجى التواصل هاتفياً بشكل يدوي باستخدام الرقم أعلاه أو المتابعة عبر المحادثة داخل التطبيق.'
                                                    : 'No SMS or WhatsApp provider is configured. Contact the farmer manually using the phone number above, or reply in-app.')
                                              : (ticket.capabilities.emailConfigured
                                                    ? (isAr
                                                          ? 'خدمة البريد الإلكتروني مُعدّة. سيتم إرسال نسخة عند رد فريق الدعم.'
                                                          : 'Email transport is configured. A copy will be sent when support replies.')
                                                    : (isAr
                                                          ? 'تنبيه: SMTP غير مُعدّ حالياً (MAIL_MAILER=log) — لن يُرسل بريد فعلي، لكن المحادثة داخل التطبيق تعمل بشكل كامل.'
                                                          : 'Note: SMTP is not configured (MAIL_MAILER=log). No real email is sent, while in-app replies remain fully active.')),
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: const Color(0xFF92400E),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    DropdownButtonFormField<String>(
                                      key: const Key('admin_ticket_status_dropdown'),
                                      value: ticket.status,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: isAr
                                            ? 'حالة التذكرة'
                                            : 'Ticket Status',
                                      ),
                                      items: SupportStatuses.all
                                          .map(
                                            (st) => DropdownMenuItem<String>(
                                              value: st,
                                              child: Text(
                                                SupportStatuses.label(
                                                  st,
                                                  isAr: isAr,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: _isUpdatingStatus
                                          ? null
                                          : (val) {
                                              if (val != null) _updateStatus(val);
                                            },
                                    ),
                                    if (_staff.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      DropdownButtonFormField<int?>(
                                        key: const Key('admin_ticket_assign_dropdown'),
                                        isExpanded: true,
                                        value: _staff.any(
                                          (s) => s.userId == ticket.assignedTo,
                                        )
                                            ? ticket.assignedTo
                                            : null,
                                        decoration: InputDecoration(
                                          labelText: isAr
                                              ? 'تعيين إلى مسؤول الدعم'
                                              : 'Assign to Support Staff',
                                        ),
                                        items: [
                                          DropdownMenuItem<int?>(
                                            value: null,
                                            child: Text(
                                              isAr ? 'غير معيّن' : 'Unassigned',
                                            ),
                                          ),
                                          ..._staff.map(
                                            (m) => DropdownMenuItem<int?>(
                                              value: m.userId,
                                              child: Text(m.fullName),
                                            ),
                                          ),
                                        ],
                                        onChanged: _isAssigning ? null : _assignStaff,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],

                            // Attachments summary
                            if (ticket.attachments.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                isAr ? 'المرفقات' : 'Attachments',
                                style: AppTextStyles.labelLg.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final att in ticket.attachments)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.outlineVariant
                                            .withValues(alpha: 0.4),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.attach_file,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            att.fileName,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodySm.copyWith(
                                              color: textColor,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${(att.fileSize / 1024).toStringAsFixed(1)} KB',
                                          style: AppTextStyles.labelSm.copyWith(
                                            color: subColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],

                            // Conversation History
                            const SizedBox(height: 18),
                            Text(
                              isAr
                                  ? 'سجل المحادثة (${ticket.replies.length})'
                                  : 'Conversation History (${ticket.replies.length})',
                              style: AppTextStyles.labelLg.copyWith(
                                color: textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (ticket.replies.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isAr
                                      ? 'لا توجد ردود حتى الآن.'
                                      : 'No replies yet.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: subColor,
                                  ),
                                ),
                              )
                            else
                              for (final reply in ticket.replies)
                                _ReplyBubble(
                                  reply: reply,
                                  isAr: isAr,
                                  isDark: isDark,
                                  emailNote: reply.isAdmin
                                      ? _emailStatusBannerText(
                                          reply.emailDeliveryStatus,
                                          isAr,
                                        )
                                      : null,
                                  formattedDate: _formatDate(reply.createdAt),
                                ),

                            // Reply Input Composer
                            const SizedBox(height: 16),
                            if (widget.isAdmin)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: _requestMoreInfo,
                                onChanged: (v) => setState(
                                  () => _requestMoreInfo = v ?? false,
                                ),
                                title: Text(
                                  isAr
                                      ? 'طلب معلومات إضافية من المزارع (تغيير الحالة إلى بانتظار رد المزارع)'
                                      : 'Request more info (set status to Waiting for Farmer)',
                                  style: AppTextStyles.bodySm.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            TextField(
                              key: const Key('support_reply_field'),
                              controller: _replyCtrl,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: isAr ? 'إضافة رد' : 'Add a reply',
                                hintText: isAr
                                    ? 'اكتب ردك هنا...'
                                    : 'Write your message here...',
                                errorText: _replyError,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              key: const Key('support_reply_submit_button'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryContainer,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(46),
                              ),
                              onPressed: _isSending ? null : _sendReply,
                              icon: _isSending
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded, size: 18),
                              label: Text(
                                _isSending
                                    ? (isAr ? 'جاري الإرسال...' : 'Sending...')
                                    : (isAr ? 'إرسال الرد' : 'Send Reply'),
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.text,
    required this.subColor,
  });

  final IconData icon;
  final String text;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: subColor),
        const SizedBox(width: 4),
        Text(text, style: AppTextStyles.labelSm.copyWith(color: subColor)),
      ],
    );
  }
}

class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble({
    required this.reply,
    required this.isAr,
    required this.isDark,
    required this.formattedDate,
    this.emailNote,
  });

  final SupportReplyModel reply;
  final bool isAr;
  final bool isDark;
  final String formattedDate;
  final String? emailNote;

  @override
  Widget build(BuildContext context) {
    final isAdmin = reply.isAdmin;
    final bg = isAdmin
        ? (isDark ? const Color(0xFF1F3A22) : const Color(0xFFEAF5EA))
        : (isDark ? AppColors.inverseSurface : AppColors.surfaceContainerLow);
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isAdmin
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isAdmin
                  ? AppColors.primaryContainer.withValues(alpha: 0.35)
                  : AppColors.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    isAdmin
                        ? (isAr ? 'فريق الدعم' : 'Support Team')
                        : (reply.senderName?.isNotEmpty == true
                              ? reply.senderName!
                              : (isAr ? 'المزارع' : 'Farmer')),
                    style: AppTextStyles.labelSm.copyWith(
                      color: isAdmin ? AppColors.primary : subColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    formattedDate,
                    style: AppTextStyles.labelSm.copyWith(
                      color: subColor,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // User-generated message — NEVER translated!
              Text(
                reply.message,
                style: AppTextStyles.bodySm.copyWith(
                  color: textColor,
                  height: 1.5,
                ),
              ),
              if (emailNote != null) ...[
                const SizedBox(height: 6),
                Text(
                  emailNote!,
                  style: AppTextStyles.labelSm.copyWith(
                    color: const Color(0xFF92400E),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
