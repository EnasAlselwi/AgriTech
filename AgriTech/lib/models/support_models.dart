import 'package:flutter/material.dart';

/// Canonical categories matching the Laravel `support_tickets.issue_type` CHECK constraint.
abstract final class SupportCategories {
  static const List<String> primary = [
    'account',
    'farmer_profile',
    'sensor',
    'sensor_readings',
    'plant_diagnosis',
    'product',
    'marketplace',
    'general_inquiry',
    'complaint_suggestion',
  ];

  static String label(String key, {required bool isAr}) {
    return switch (key) {
      'account' =>
        isAr ? 'مشاكل الحساب وتسجيل الدخول' : 'Account & Login Issues',
      'farmer_profile' =>
        isAr ? 'مشاكل ملف المزارع' : 'Farmer Profile Issues',
      'sensor' =>
        isAr ? 'ربط وحدة ESP32 والحساسات' : 'ESP32 & Sensor Connection',
      'sensor_readings' => isAr ? 'قراءات الحساسات' : 'Sensor Readings',
      'plant_diagnosis' =>
        isAr ? 'تشخيص أمراض النبات' : 'Plant Disease Diagnosis',
      'product' => isAr ? 'إدارة المنتجات' : 'Product Management',
      'marketplace' => isAr ? 'السوق والطلبات' : 'Marketplace & Orders',
      'general_inquiry' => isAr ? 'استفسار عام' : 'General Inquiry',
      'complaint_suggestion' =>
        isAr ? 'شكوى أو اقتراح' : 'Complaint or Suggestion',
      // Legacy backward-compatibility keys
      'technical' => isAr ? 'مشكلة تقنية' : 'Technical Issue',
      'farm_management' =>
        isAr ? 'إدارة المزارع والحقول' : 'Farm & Field Management',
      'reservation_order' =>
        isAr ? 'الطلبات والحجوزات' : 'Orders & Reservations',
      'other' => isAr ? 'أخرى' : 'Other',
      _ => key,
    };
  }
}

/// Canonical ticket statuses matching Laravel `support_tickets.ticket_status`.
abstract final class SupportStatuses {
  static const List<String> all = [
    'open',
    'under_review',
    'in_progress',
    'waiting_for_farmer',
    'resolved',
    'closed',
  ];

  static String label(String status, {required bool isAr}) {
    return switch (status) {
      'open' => isAr ? 'جديدة' : 'New',
      'under_review' => isAr ? 'قيد المراجعة' : 'Under Review',
      'in_progress' => isAr ? 'قيد المعالجة' : 'In Progress',
      'waiting_for_farmer' =>
        isAr ? 'بانتظار رد المزارع' : 'Waiting for Farmer',
      'resolved' => isAr ? 'تم الحل' : 'Resolved',
      'closed' => isAr ? 'مغلقة' : 'Closed',
      _ => status,
    };
  }

  static Color badgeBg(String status) {
    return switch (status) {
      'open' => const Color(0xFFDBEAFE),
      'under_review' => const Color(0xFFEDE9FE),
      'in_progress' => const Color(0xFFFEF3C7),
      'waiting_for_farmer' => const Color(0xFFFFEDD5),
      'resolved' => const Color(0xFFE8F6E8),
      'closed' => const Color(0xFFE5E7EB),
      _ => const Color(0xFFF3F4F6),
    };
  }

  static Color badgeFg(String status) {
    return switch (status) {
      'open' => const Color(0xFF1D4ED8),
      'under_review' => const Color(0xFF6D28D9),
      'in_progress' => const Color(0xFFB45309),
      'waiting_for_farmer' => const Color(0xFFC2410C),
      'resolved' => const Color(0xFF166534),
      'closed' => const Color(0xFF374151),
      _ => const Color(0xFF4B5563),
    };
  }
}

class SupportStaffMemberModel {
  const SupportStaffMemberModel({
    required this.userId,
    required this.fullName,
    required this.role,
  });

  final int userId;
  final String fullName;
  final String role;

  factory SupportStaffMemberModel.fromJson(Map<String, dynamic> json) {
    return SupportStaffMemberModel(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: (json['full_name'] ?? '').toString(),
      role: (json['role'] ?? 'admin').toString(),
    );
  }
}

class SupportReplyModel {
  const SupportReplyModel({
    required this.id,
    required this.ticketId,
    required this.senderId,
    required this.senderRole,
    required this.message,
    this.senderName,
    this.emailDeliveryStatus,
    this.createdAt,
  });

  final int id;
  final int ticketId;
  final int senderId;
  final String senderRole;
  final String? senderName;
  final String message;
  final String? emailDeliveryStatus;
  final DateTime? createdAt;

  bool get isAdmin => senderRole == 'admin';

  factory SupportReplyModel.fromJson(Map<String, dynamic> json) {
    return SupportReplyModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ticketId: (json['ticket_id'] as num?)?.toInt() ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt() ?? 0,
      senderRole: (json['sender_role'] ?? 'farmer').toString(),
      senderName: json['sender_name']?.toString(),
      message: (json['message'] ?? '').toString(),
      emailDeliveryStatus: json['email_delivery_status']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class SupportAttachmentModel {
  const SupportAttachmentModel({
    required this.id,
    required this.ticketId,
    required this.fileName,
    required this.fileType,
    required this.fileSize,
    required this.downloadUrl,
    this.createdAt,
  });

  final int id;
  final int ticketId;
  final String fileName;
  final String fileType;
  final int fileSize;
  final String downloadUrl;
  final DateTime? createdAt;

  factory SupportAttachmentModel.fromJson(Map<String, dynamic> json) {
    return SupportAttachmentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ticketId: (json['ticket_id'] as num?)?.toInt() ?? 0,
      fileName: (json['file_name'] ?? '').toString(),
      fileType: (json['file_type'] ?? '').toString(),
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      downloadUrl: (json['download_url'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class SupportContactCapabilities {
  const SupportContactCapabilities({
    this.emailConfigured = false,
    this.smsConfigured = false,
    this.whatsappConfigured = false,
  });

  final bool emailConfigured;
  final bool smsConfigured;
  final bool whatsappConfigured;

  factory SupportContactCapabilities.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SupportContactCapabilities();
    return SupportContactCapabilities(
      emailConfigured: json['email_configured'] == true,
      smsConfigured: json['sms_configured'] == true,
      whatsappConfigured: json['whatsapp_configured'] == true,
    );
  }
}

class SupportOwnerInfo {
  const SupportOwnerInfo({
    required this.userId,
    required this.fullName,
    required this.role,
    required this.email,
    this.phone,
  });

  final int userId;
  final String fullName;
  final String role;
  final String email;
  final String? phone;

  factory SupportOwnerInfo.fromJson(Map<String, dynamic> json) {
    return SupportOwnerInfo(
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      fullName: (json['full_name'] ?? '').toString(),
      role: (json['role'] ?? 'farmer').toString(),
      email: (json['email'] ?? '').toString(),
      phone: json['phone']?.toString(),
    );
  }
}

class SupportTicketModel {
  const SupportTicketModel({
    required this.id,
    required this.ticketNumber,
    required this.userId,
    required this.category,
    required this.subject,
    required this.description,
    required this.preferredContact,
    required this.status,
    required this.priority,
    this.assignedTo,
    this.assigneeName,
    this.repliesCount = 0,
    this.attachmentsCount = 0,
    this.createdAt,
    this.updatedAt,
    this.resolvedAt,
    this.owner,
    this.capabilities = const SupportContactCapabilities(),
    this.replies = const [],
    this.attachments = const [],
  });

  final int id;
  final String ticketNumber;
  final int userId;
  final String category;
  final String subject;
  final String description;
  final String preferredContact; // 'email' | 'phone'
  final String status;
  final String priority;
  final int? assignedTo;
  final String? assigneeName;
  final int repliesCount;
  final int attachmentsCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? resolvedAt;
  final SupportOwnerInfo? owner;
  final SupportContactCapabilities capabilities;
  final List<SupportReplyModel> replies;
  final List<SupportAttachmentModel> attachments;

  factory SupportTicketModel.fromJson(Map<String, dynamic> json) {
    final assigneeJson = json['assignee'];
    final userJson = json['user'];
    final capJson = json['contact_capabilities'];
    final rawReplies = json['replies'];
    final rawAttachments = json['attachments'];
    final idVal = (json['id'] ?? json['ticket_id'] as num?);
    final ticketId = idVal is num ? idVal.toInt() : int.tryParse('$idVal') ?? 0;

    return SupportTicketModel(
      id: ticketId,
      ticketNumber: (json['ticket_number'] ?? '#$ticketId').toString(),
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      category: (json['category'] ?? json['issue_type'] ?? 'general_inquiry')
          .toString(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? json['issue_details'] ?? '').toString(),
      preferredContact: (json['preferred_contact'] ?? 'email').toString(),
      status: (json['status'] ?? json['ticket_status'] ?? 'open').toString(),
      priority: (json['priority'] ?? 'normal').toString(),
      assignedTo: (json['assigned_to'] as num?)?.toInt(),
      assigneeName: assigneeJson is Map<String, dynamic>
          ? assigneeJson['full_name']?.toString()
          : null,
      repliesCount: (json['replies_count'] as num?)?.toInt() ?? 0,
      attachmentsCount: (json['attachments_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
      resolvedAt: json['resolved_at'] != null
          ? DateTime.tryParse(json['resolved_at'].toString())
          : null,
      owner: userJson is Map<String, dynamic>
          ? SupportOwnerInfo.fromJson(userJson)
          : null,
      capabilities: capJson is Map<String, dynamic>
          ? SupportContactCapabilities.fromJson(capJson)
          : const SupportContactCapabilities(),
      replies: rawReplies is List
          ? rawReplies
                .whereType<Map<String, dynamic>>()
                .map(SupportReplyModel.fromJson)
                .toList()
          : const [],
      attachments: rawAttachments is List
          ? rawAttachments
                .whereType<Map<String, dynamic>>()
                .map(SupportAttachmentModel.fromJson)
                .toList()
          : const [],
    );
  }
}

class SupportAdminListResult {
  const SupportAdminListResult({
    required this.tickets,
    required this.counts,
  });

  final List<SupportTicketModel> tickets;
  final Map<String, int> counts;

  int countOf(String status) => counts[status] ?? 0;
  int get total => counts['total'] ?? tickets.length;
}
