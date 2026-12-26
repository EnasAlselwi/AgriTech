import '../../core/localization/app_strings.dart';

/// Canonical user role enum aligned with AgriTech OpenAPI v2.0.0 (`admin`, `farmer`, `buyer`).
enum UserRole {
  farmer,
  admin,
  buyer;

  String get apiValue => name;

  String get labelAr {
    switch (this) {
      case UserRole.admin:
        return AppStrings.tr('مسؤول النظام');
      case UserRole.farmer:
        return AppStrings.tr('مزارع');
      case UserRole.buyer:
        return AppStrings.tr('مشتري');
    }
  }

  static UserRole fromApi(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'buyer':
        return UserRole.buyer;
      case 'farmer':
      default:
        return UserRole.farmer;
    }
  }
}

/// Supported Firebase-backed social authentication providers in Laravel API v2.0.0.
enum SocialAuthProvider {
  google('google', 'Google'),
  facebook('facebook', 'Facebook');

  const SocialAuthProvider(this.apiValue, this.displayName);

  final String apiValue;
  final String displayName;

  static SocialAuthProvider? fromApi(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'google':
        return SocialAuthProvider.google;
      case 'facebook':
        return SocialAuthProvider.facebook;
      default:
        return null;
    }
  }
}

class FarmerProfileModel {
  const FarmerProfileModel({
    required this.farmerId,
    required this.userId,
    required this.fullName,
    this.governorate,
    this.district,
    this.avatarUrl,
  });

  final int farmerId;
  final int userId;
  final String fullName;
  final String? governorate;
  final String? district;
  final String? avatarUrl;

  factory FarmerProfileModel.fromJson(Map<String, dynamic> json) {
    return FarmerProfileModel(
      farmerId: _parseInt(json['farmer_id']),
      userId: _parseInt(json['user_id']),
      fullName: (json['full_name'] ?? '').toString(),
      governorate: json['governorate']?.toString(),
      district: json['district']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'farmer_id': farmerId,
    'user_id': userId,
    'full_name': fullName,
    'governorate': governorate,
    'district': district,
    'avatar_url': avatarUrl,
  };
}

class BuyerProfileModel {
  const BuyerProfileModel({
    required this.buyerId,
    required this.userId,
    required this.buyerName,
    required this.profileStatus,
  });

  final int buyerId;
  final int userId;
  final String buyerName;
  final String profileStatus; // 'incomplete' | 'complete'

  bool get isComplete => profileStatus == 'complete';

  factory BuyerProfileModel.fromJson(Map<String, dynamic> json) {
    return BuyerProfileModel(
      buyerId: _parseInt(json['buyer_id']),
      userId: _parseInt(json['user_id']),
      buyerName: (json['buyer_name'] ?? '').toString(),
      profileStatus: (json['profile_status'] ?? 'incomplete').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'buyer_id': buyerId,
    'user_id': userId,
    'buyer_name': buyerName,
    'profile_status': profileStatus,
  };
}

/// Authenticated user entity matching OpenAPI v2.0.0 `User` + nested `farmer`/`buyer`.
class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.role,
    required this.accountStatus,
    this.phone,
    this.emailVerifiedAt,
    this.preferredLanguage = 'ar',
    this.notificationsEnabled = true,
    this.avatarUrl,
    this.registrationDate,
    this.farmerProfile,
    this.buyerProfile,
  });

  final int userId;
  final String username;
  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final UserRole role;
  final String accountStatus; // 'active' | 'suspended' | 'deactivated'
  final DateTime? emailVerifiedAt;
  final String preferredLanguage;
  final bool notificationsEnabled;
  final String? avatarUrl;
  final DateTime? registrationDate;
  final FarmerProfileModel? farmerProfile;
  final BuyerProfileModel? buyerProfile;

  bool get isActive => accountStatus == 'active';
  bool get isEmailVerified => emailVerifiedAt != null;
  bool get isAdmin => role == UserRole.admin;
  bool get isFarmer => role == UserRole.farmer;
  bool get isBuyer => role == UserRole.buyer;
  bool get hasPhone => phone != null && phone!.trim().isNotEmpty;

  String get fullName {
    if (farmerProfile != null && farmerProfile!.fullName.trim().isNotEmpty) {
      return farmerProfile!.fullName.trim();
    }
    if (buyerProfile != null && buyerProfile!.buyerName.trim().isNotEmpty) {
      return buyerProfile!.buyerName.trim();
    }
    final combined = '$firstName $lastName'.trim();
    return combined.isNotEmpty ? combined : username;
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final farmerRaw = json['farmer'];
    final buyerRaw = json['buyer'];
    final regRaw = json['registration_date']?.toString();
    final verifiedRaw = json['email_verified_at']?.toString();
    final notifRaw = json['notifications_enabled'];

    return AuthUser(
      userId: _parseInt(json['user_id']),
      username: (json['username'] ?? '').toString(),
      firstName: (json['first_name'] ?? '').toString(),
      lastName: (json['last_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: json['phone']?.toString(),
      role: UserRole.fromApi(json['role']?.toString()),
      accountStatus: (json['account_status'] ?? 'active').toString(),
      emailVerifiedAt: verifiedRaw != null && verifiedRaw.isNotEmpty
          ? DateTime.tryParse(verifiedRaw)
          : null,
      preferredLanguage: (json['preferred_language'] ?? 'ar').toString(),
      notificationsEnabled: notifRaw is bool
          ? notifRaw
          : (notifRaw?.toString() != '0' && notifRaw?.toString() != 'false'),
      avatarUrl: json['avatar_url']?.toString(),
      registrationDate: regRaw != null && regRaw.isNotEmpty
          ? DateTime.tryParse(regRaw)
          : null,
      farmerProfile: farmerRaw is Map<String, dynamic>
          ? FarmerProfileModel.fromJson(farmerRaw)
          : (farmerRaw is Map
                ? FarmerProfileModel.fromJson(
                    Map<String, dynamic>.from(farmerRaw),
                  )
                : null),
      buyerProfile: buyerRaw is Map<String, dynamic>
          ? BuyerProfileModel.fromJson(buyerRaw)
          : (buyerRaw is Map
                ? BuyerProfileModel.fromJson(
                    Map<String, dynamic>.from(buyerRaw),
                  )
                : null),
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'username': username,
    'first_name': firstName,
    'last_name': lastName,
    'email': email,
    'phone': phone,
    'role': role.apiValue,
    'account_status': accountStatus,
    'email_verified_at': emailVerifiedAt?.toIso8601String(),
    'preferred_language': preferredLanguage,
    'notifications_enabled': notificationsEnabled,
    'avatar_url': avatarUrl,
    'registration_date': registrationDate?.toIso8601String(),
    'farmer': farmerProfile?.toJson(),
    'buyer': buyerProfile?.toJson(),
  };
}

/// Laravel Sanctum authentication response payload (`AuthSessionResponse.data`).
class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    this.tokenType = 'Bearer',
    this.provider,
    this.message,
    this.verificationEmailSent = true,
    this.mailDelivery,
  });

  final String token;
  final String tokenType;
  final SocialAuthProvider? provider;
  final AuthUser user;
  final String? message;
  final bool verificationEmailSent;
  final String? mailDelivery;

  factory AuthSession.fromEnvelopeJson(Map<String, dynamic> envelope) {
    final rawData = envelope['data'];
    if (rawData is! Map) {
      throw const FormatException('Missing data object in auth response.');
    }
    final data = Map<String, dynamic>.from(rawData);
    final token = (data['token'] ?? '').toString().trim();
    final rawUser = data['user'];
    if (token.isEmpty || rawUser is! Map) {
      throw const FormatException(
        'Missing token or user in auth response data.',
      );
    }

    return AuthSession(
      token: token,
      tokenType: (data['token_type'] ?? 'Bearer').toString(),
      provider: SocialAuthProvider.fromApi(data['provider']?.toString()),
      user: AuthUser.fromJson(Map<String, dynamic>.from(rawUser)),
      message: envelope['message']?.toString(),
      verificationEmailSent: data['verification_email_sent'] is bool
          ? data['verification_email_sent'] as bool
          : true,
      mailDelivery: data['mail_delivery']?.toString(),
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
