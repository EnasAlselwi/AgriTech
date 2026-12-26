import '../../models/support_models.dart';
import '../network/api_client.dart';

class SupportApiService {
  SupportApiService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<SupportTicketModel> createTicket({
    required String category,
    required String subject,
    required String description,
    required String preferredContact,
    String priority = 'normal',
    required String clientEventId,
  }) async {
    final res = await _apiClient.post(
      '/support/tickets',
      data: {
        'category': category,
        'subject': subject,
        'description': description,
        'preferred_contact': preferredContact,
        'priority': priority,
        'client_event_id': clientEventId,
      },
    );
    final body = _asMap(res);
    final data = _asMap(body['data']);
    return SupportTicketModel.fromJson(data);
  }

  Future<List<SupportTicketModel>> fetchMyTickets({
    String? status,
    String? category,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'all') {
      query['status'] = status;
    }
    if (category != null && category.isNotEmpty && category != 'all') {
      query['category'] = category;
    }
    final res = await _apiClient.get(
      '/support/tickets',
      queryParameters: query.isEmpty ? null : query,
    );
    final body = _asMap(res);
    final list = body['data'];
    if (list is! List) return const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SupportTicketModel.fromJson)
        .toList();
  }

  Future<SupportTicketModel> fetchTicketDetails(
    int ticketId, {
    bool isAdmin = false,
  }) async {
    final path = isAdmin
        ? '/admin/support/tickets/$ticketId'
        : '/support/tickets/$ticketId';
    final res = await _apiClient.get(path);
    final body = _asMap(res);
    final data = _asMap(body['data']);
    return SupportTicketModel.fromJson(data);
  }

  Future<({SupportReplyModel reply, String? ticketStatus, String? emailStatus})>
  sendReply({
    required int ticketId,
    required String message,
    required String clientEventId,
    bool isAdmin = false,
    String? status,
    bool requestMoreInfo = false,
  }) async {
    final path = isAdmin
        ? '/admin/support/tickets/$ticketId/replies'
        : '/support/tickets/$ticketId/replies';
    final payload = <String, dynamic>{
      'message': message,
      'client_event_id': clientEventId,
    };
    if (isAdmin) {
      if (status != null && status.isNotEmpty) {
        payload['status'] = status;
      }
      if (requestMoreInfo) {
        payload['request_more_info'] = true;
      }
    }
    final res = await _apiClient.post(path, data: payload);
    final body = _asMap(res);
    return (
      reply: SupportReplyModel.fromJson(_asMap(body['data'])),
      ticketStatus: body['ticket_status']?.toString(),
      emailStatus: body['email_delivery_status']?.toString(),
    );
  }

  Future<SupportAdminListResult> fetchAdminTickets({
    String? status,
    String? category,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'all') {
      query['status'] = status;
    }
    if (category != null && category.isNotEmpty && category != 'all') {
      query['category'] = category;
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final res = await _apiClient.get(
      '/admin/support/tickets',
      queryParameters: query.isEmpty ? null : query,
    );
    final body = _asMap(res);
    final list = body['data'];
    final tickets = list is List
        ? list
              .whereType<Map<String, dynamic>>()
              .map(SupportTicketModel.fromJson)
              .toList()
        : <SupportTicketModel>[];
    final countsRaw = body['counts'];
    final counts = <String, int>{};
    if (countsRaw is Map) {
      countsRaw.forEach((k, v) {
        if (v is num) counts[k.toString()] = v.toInt();
      });
    }
    return SupportAdminListResult(tickets: tickets, counts: counts);
  }

  Future<List<SupportStaffMemberModel>> fetchAdminStaff() async {
    final res = await _apiClient.get('/admin/support/staff');
    final body = _asMap(res);
    final list = body['data'];
    if (list is! List) return const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SupportStaffMemberModel.fromJson)
        .toList();
  }

  Future<SupportTicketModel> updateTicketStatus({
    required int ticketId,
    required String status,
  }) async {
    final res = await _apiClient.patch(
      '/admin/support/tickets/$ticketId/status',
      data: {'status': status, 'ticket_status': status},
    );
    final body = _asMap(res);
    return SupportTicketModel.fromJson(_asMap(body['data']));
  }

  Future<SupportTicketModel> assignTicket({
    required int ticketId,
    required int? assignedTo,
  }) async {
    final res = await _apiClient.patch(
      '/admin/support/tickets/$ticketId/assign',
      data: {'assigned_to': assignedTo},
    );
    final body = _asMap(res);
    return SupportTicketModel.fromJson(_asMap(body['data']));
  }

  Map<String, dynamic> _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return const {};
  }
}
