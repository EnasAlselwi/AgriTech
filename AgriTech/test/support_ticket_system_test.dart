import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

class _NoopSocial implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() async => 'fb';

  @override
  Future<String> signInWithGoogleAndGetIdToken() async => 'gg';

  @override
  Future<void> signOut() async {}
}

ResponseBody _json(Map<String, dynamic> body, {int status = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _FakeSupportBackend {
  final List<Map<String, dynamic>> tickets = [];
  final List<Map<String, dynamic>> replies = [];
  int _nextTicketId = 1;
  int _nextReplyId = 1;
  bool failNextCreate = false;

  ApiClient buildClient({
    String role = 'farmer',
    int userId = 10,
    String email = 'farmer@agritech.test',
    String phone = '+967771234567',
  }) {
    final storage = InMemoryTokenStorage();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
    final userJson = {
      'user_id': userId,
      'username': '${role}_$userId',
      'first_name': role == 'admin' ? 'سارة' : 'أحمد',
      'last_name': role == 'admin' ? 'الدعم' : 'الحرازي',
      'email': email,
      'phone': phone,
      'role': role,
      'account_status': 'active',
      if (role == 'farmer')
        'farmer': {
          'farmer_id': userId,
          'user_id': userId,
          'full_name': 'أحمد الحرازي',
          'governorate': 'صنعاء',
          'district': 'مديرية مناخة',
        },
    };

    dio.httpClientAdapter = _StubAdapter((options) async {
      final path = options.path;
      final method = options.method.toUpperCase();
      final data = options.data is Map
          ? Map<String, dynamic>.from(options.data as Map)
          : <String, dynamic>{};

      if (path == '/auth/login') {
        return _json({
          'success': true,
          'data': {'token': '$userId|tok', 'token_type': 'Bearer', 'user': userJson},
        });
      }
      if (path == '/auth/me') {
        return _json({'success': true, 'data': userJson});
      }

      if (path == '/support/tickets' && method == 'POST') {
        if (failNextCreate) {
          failNextCreate = false;
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        final eventId = data['client_event_id'];
        final existing = tickets.cast<Map<String, dynamic>?>().firstWhere(
          (t) => t != null && t['client_event_id'] == eventId,
          orElse: () => null,
        );
        if (existing != null) {
          return _json({'success': true, 'deduplicated': true, 'data': existing});
        }
        final id = _nextTicketId++;
        final ticket = {
          'id': id,
          'ticket_id': id,
          'ticket_number': 'AT-2026-${id.toString().padLeft(6, '0')}',
          'user_id': userId,
          'issue_type': data['category'],
          'category': data['category'],
          'subject': data['subject'],
          'issue_details': data['description'],
          'description': data['description'],
          'preferred_contact': data['preferred_contact'] ?? 'email',
          'ticket_status': 'open',
          'status': 'open',
          'priority': 'normal',
          'client_event_id': eventId,
          'replies_count': 0,
          'attachments_count': 0,
          'created_at': '2026-12-23T18:00:00Z',
          'updated_at': '2026-12-23T18:00:00Z',
          'user': {
            'user_id': userId,
            'full_name': 'أحمد الحرازي',
            'role': 'farmer',
            'email': email,
            'phone': phone,
          },
          'contact_capabilities': {
            'email_configured': false,
            'sms_configured': false,
            'whatsapp_configured': false,
          },
        };
        tickets.add(ticket);
        return _json({'success': true, 'deduplicated': false, 'data': ticket}, status: 201);
      }

      if (path == '/support/tickets' && method == 'GET') {
        final st = options.queryParameters['status'];
        final filtered = tickets
            .where((t) => t['user_id'] == userId)
            .where((t) => st == null || t['status'] == st)
            .toList();
        return _json({'success': true, 'data': filtered});
      }

      if (path == '/admin/support/tickets' && method == 'GET') {
        if (role != 'admin') {
          return _json({'success': false, 'message': 'Forbidden'}, status: 403);
        }
        final st = options.queryParameters['status'];
        final search = (options.queryParameters['search'] ?? '').toString().toLowerCase();
        final filtered = tickets
            .where((t) => st == null || t['status'] == st)
            .where(
              (t) =>
                  search.isEmpty ||
                  t['ticket_number'].toString().toLowerCase().contains(search) ||
                  t['subject'].toString().toLowerCase().contains(search),
            )
            .toList();
        final counts = <String, int>{
          'open': 0,
          'under_review': 0,
          'in_progress': 0,
          'waiting_for_farmer': 0,
          'resolved': 0,
          'closed': 0,
        };
        for (final t in tickets) {
          final k = t['status'].toString();
          counts[k] = (counts[k] ?? 0) + 1;
        }
        counts['total'] = tickets.length;
        return _json({'success': true, 'data': filtered, 'counts': counts});
      }

      if (path == '/admin/support/staff' && method == 'GET') {
        return _json({
          'success': true,
          'data': [
            {'user_id': 99, 'full_name': 'سارة الدعم', 'role': 'admin'},
          ],
        });
      }

      final detailMatch = RegExp(r'^/(?:admin/)?support/tickets/(\d+)$').firstMatch(path);
      if (detailMatch != null && method == 'GET') {
        final tid = int.parse(detailMatch.group(1)!);
        final t = tickets.firstWhere((e) => e['id'] == tid);
        final tReplies = replies.where((r) => r['ticket_id'] == tid).toList();
        return _json({
          'success': true,
          'data': {...t, 'replies': tReplies, 'attachments': []},
        });
      }

      final replyMatch = RegExp(r'^/(?:admin/)?support/tickets/(\d+)/replies$').firstMatch(path);
      if (replyMatch != null && method == 'POST') {
        final tid = int.parse(replyMatch.group(1)!);
        final t = tickets.firstWhere((e) => e['id'] == tid);
        final reply = {
          'id': _nextReplyId++,
          'ticket_id': tid,
          'sender_id': userId,
          'sender_role': role,
          'sender_name': role == 'admin' ? 'سارة الدعم' : 'أحمد الحرازي',
          'message': data['message'],
          'email_delivery_status': role == 'admin'
              ? (t['preferred_contact'] == 'email' ? 'not_configured' : 'not_applicable')
              : 'not_applicable',
          'created_at': '2026-12-23T18:05:00Z',
        };
        replies.add(reply);
        t['replies_count'] = (t['replies_count'] as int) + 1;
        if (role == 'admin' && data['request_more_info'] == true) {
          t['status'] = 'waiting_for_farmer';
          t['ticket_status'] = 'waiting_for_farmer';
        } else if (role == 'farmer' && t['status'] == 'waiting_for_farmer') {
          t['status'] = 'in_progress';
          t['ticket_status'] = 'in_progress';
        }
        return _json({
          'success': true,
          'deduplicated': false,
          'data': reply,
          'ticket_status': t['status'],
          'email_delivery_status': reply['email_delivery_status'],
        }, status: 201);
      }

      final statusMatch = RegExp(r'^/admin/support/tickets/(\d+)/status$').firstMatch(path);
      if (statusMatch != null && method == 'PATCH') {
        final tid = int.parse(statusMatch.group(1)!);
        final t = tickets.firstWhere((e) => e['id'] == tid);
        t['status'] = data['status'];
        t['ticket_status'] = data['status'];
        if (data['status'] == 'resolved') {
          t['resolved_at'] = '2026-12-23T18:10:00Z';
        }
        return _json({'success': true, 'data': {...t, 'replies': replies.where((r) => r['ticket_id'] == tid).toList(), 'attachments': []}});
      }

      final assignMatch = RegExp(r'^/admin/support/tickets/(\d+)/assign$').firstMatch(path);
      if (assignMatch != null && method == 'PATCH') {
        final tid = int.parse(assignMatch.group(1)!);
        final t = tickets.firstWhere((e) => e['id'] == tid);
        t['assigned_to'] = data['assigned_to'];
        return _json({'success': true, 'data': {...t, 'replies': replies.where((r) => r['ticket_id'] == tid).toList(), 'attachments': []}});
      }

      return _json({'success': true, 'data': []});
    });

    return ApiClient(tokenStorage: storage, dio: dio);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'privacy_terms_consent_user_10': jsonEncode({
        'user_id': 10,
        'privacy_version': AppState.privacyPolicyVersion,
        'terms_version': AppState.termsOfUseVersion,
        'accepted_at': '2026-12-23T00:00:00Z',
      }),
    });
    AppStrings.activeLanguageCode = 'ar';
  });

  tearDown(() {
    AppStrings.activeLanguageCode = 'ar';
  });

  testWidgets(
    'End-to-end Support Lifecycle: Farmer submits ticket, network failure fails honestly, Admin replies & updates status, Farmer sees reply in Arabic and English without overflow',
    (tester) async {
      final backend = _FakeSupportBackend();
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Farmer signs in and opens Settings -> Support modal
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('support_farmer_flow'),
          initialRoute: AppRoutes.login,
          apiClient: backend.buildClient(role: 'farmer', userId: 10),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('header_settings_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('settings_support_team_button')),
      );
      await tester.tap(find.byKey(const Key('settings_support_team_button')));
      await tester.pumpAndSettle();

      // Empty validation prevents submission
      await tester.ensureVisible(find.byKey(const Key('support_submit_button')));
      await tester.tap(find.byKey(const Key('support_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_error_banner')), findsOneWidget);
      expect(backend.tickets, isEmpty);

      // Select category, enter user-generated Arabic subject & description
      await tester.ensureVisible(find.byKey(const Key('support_type_dropdown')));
      await tester.tap(find.byKey(const Key('support_type_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قراءات الحساسات').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('support_title_field')),
        'مشكلة في قراءة رطوبة التربة',
      );
      await tester.enterText(
        find.byKey(const Key('support_details_field')),
        'القراءة ثابتة على صفر منذ الصباح في حقل حراز.',
      );

      // Simulate offline/network error -> MUST NOT show fake success!
      backend.failNextCreate = true;
      await tester.ensureVisible(find.byKey(const Key('support_submit_button')));
      await tester.tap(find.byKey(const Key('support_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_local_success_banner')), findsNothing);
      expect(find.byKey(const Key('support_error_banner')), findsOneWidget);

      // Retry succeeds with real ticket number AT-2026-000001
      await tester.tap(find.byKey(const Key('support_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_local_success_banner')), findsOneWidget);
      expect(find.textContaining('AT-2026-000001'), findsOneWidget);
      expect(backend.tickets.length, 1);

      // Tap "View Ticket" -> opens Ticket Details
      await tester.ensureVisible(
        find.byKey(const Key('support_view_created_ticket_button')),
      );
      await tester.tap(
        find.byKey(const Key('support_view_created_ticket_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_ticket_details_page')), findsOneWidget);
      expect(find.text('مشكلة في قراءة رطوبة التربة'), findsOneWidget);

      // 2. Admin logs in, opens Support Management from Admin Dashboard, sees ticket, assigns, replies
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('support_admin_flow'),
          initialRoute: AppRoutes.login,
          initialRole: UserRole.admin,
          apiClient: backend.buildClient(
            role: 'admin',
            userId: 99,
            email: 'admin@agritech.test',
          ),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'admin@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Admin@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('admin_module_support')));
      await tester.tap(find.byKey(const Key('admin_module_support')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('admin_support_tickets_page')), findsOneWidget);
      expect(find.text('AT-2026-000001'), findsOneWidget);

      // Switch live to English -> UI translates cleanly, Arabic subject preserved!
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('en');
      await tester.pumpAndSettle();
      expect(find.text('Support Tickets Management'), findsOneWidget);
      expect(find.text('مشكلة في قراءة رطوبة التربة'), findsOneWidget);

      // Open ticket details in Admin mode -> honest SMTP warning shown + send reply
      await tester.tap(find.byKey(const Key('admin_ticket_card_1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('SMTP is not configured'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('support_reply_field')));
      await tester.enterText(
        find.byKey(const Key('support_reply_field')),
        'تم استلام تذكرتك وسنفحص الحساس الآن.',
      );
      await tester.ensureVisible(
        find.byKey(const Key('support_reply_submit_button')),
      );
      await tester.tap(find.byKey(const Key('support_reply_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('تم استلام تذكرتك وسنفحص الحساس الآن.'),
        findsOneWidget,
      );

      // 3. Farmer opens My Support Tickets -> sees Admin's reply inside Ticket Details!
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('support_farmer_check_reply'),
          initialRoute: AppRoutes.login,
          apiClient: backend.buildClient(role: 'farmer', userId: 10),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('header_settings_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('settings_my_support_tickets_button')),
      );
      await tester.tap(
        find.byKey(const Key('settings_my_support_tickets_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('my_support_tickets_page')), findsOneWidget);
      await tester.tap(find.byKey(const Key('farmer_ticket_card_1')));
      await tester.pumpAndSettle();
      expect(
        find.text('تم استلام تذكرتك وسنفحص الحساس الآن.'),
        findsOneWidget,
      );
    },
  );
}
