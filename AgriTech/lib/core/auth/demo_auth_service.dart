import 'auth_user.dart';

export 'auth_user.dart' show UserRole;

/// Predefined development/testing account definition.
/// Retained only for isolated local fallback references; disabled in production.
class DemoUserAccount {
  const DemoUserAccount({
    required this.id,
    required this.email,
    required this.password,
    required this.role,
    required this.fullName,
    required this.phone,
    required this.governorate,
    required this.district,
    required this.roleLabelAr,
  });

  final String id;
  final String email;
  final String password;
  final UserRole role;
  final String fullName;
  final String phone;
  final String governorate;
  final String district;
  final String roleLabelAr;

  bool get isAdmin => role == UserRole.admin;
  bool get isFarmer => role == UserRole.farmer;
}

/// Result of an authentication attempt against [DemoAuthService].
class AuthResult {
  const AuthResult._({
    required this.isSuccess,
    this.account,
    this.errorMessageAr,
  });

  factory AuthResult.success(DemoUserAccount account) =>
      AuthResult._(isSuccess: true, account: account);

  factory AuthResult.failure(String messageAr) =>
      AuthResult._(isSuccess: false, errorMessageAr: messageAr);

  final bool isSuccess;
  final DemoUserAccount? account;
  final String? errorMessageAr;
}

/// Development-only demo authentication service providing predefined
/// Admin (1 account) and Farmer (3 accounts) credentials for testing
/// role-based routing and access control.
abstract final class DemoAuthService {
  /// Disabled: authentication now uses the live Laravel Sanctum backend API.
  static bool isDemoAuthEnabled = false;

  /// Predefined Admin account (only ONE Admin account exists in the system).
  static const DemoUserAccount adminAccount = DemoUserAccount(
    id: 'usr_admin_01',
    email: 'admin@agritech.test',
    password: 'Admin@12345',
    role: UserRole.admin,
    fullName: 'مدير النظام الرئيسي',
    phone: '+967 770 100 001',
    governorate: 'صنعاء',
    district: 'الإدارة العامة - صنعاء',
    roleLabelAr: 'مسؤول النظام',
  );

  /// Predefined Farmer demo accounts (3 accounts).
  static const List<DemoUserAccount> farmerAccounts = [
    DemoUserAccount(
      id: 'usr_farmer_01',
      email: 'farmer1@agritech.test',
      password: 'Farmer@12345',
      role: UserRole.farmer,
      fullName: 'أحمد صالح الحرازي',
      phone: '+967 771 234 501',
      governorate: 'صنعاء',
      district: 'مديرية مناخة - حراز',
      roleLabelAr: 'مزارع',
    ),
    DemoUserAccount(
      id: 'usr_farmer_02',
      email: 'farmer2@agritech.test',
      password: 'Farmer@12345',
      role: UserRole.farmer,
      fullName: 'محمد عبدالله اليافعي',
      phone: '+967 772 345 602',
      governorate: 'إب',
      district: 'مديرية ذي السفال',
      roleLabelAr: 'مزارع',
    ),
    DemoUserAccount(
      id: 'usr_farmer_03',
      email: 'farmer3@agritech.test',
      password: 'Farmer@12345',
      role: UserRole.farmer,
      fullName: 'خالد يحيى المطري',
      phone: '+967 773 456 703',
      governorate: 'صنعاء',
      district: 'مديرية بني مطر',
      roleLabelAr: 'مزارع',
    ),
  ];

  /// Complete list of predefined demo accounts (1 Admin + 3 Farmers).
  static const List<DemoUserAccount> allDemoAccounts = [
    adminAccount,
    ...farmerAccounts,
  ];

  /// Authenticates [email] and [password] against the predefined demo accounts.
  /// Enforces strict credential matching and prevents unauthorized Admin elevation.
  static AuthResult authenticate({
    required String email,
    required String password,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedPassword = password.trim();

    if (normalizedEmail.isEmpty || trimmedPassword.isEmpty) {
      return AuthResult.failure('يرجى إدخال البريد الإلكتروني وكلمة المرور.');
    }

    if (isDemoAuthEnabled) {
      for (final account in allDemoAccounts) {
        if (account.email.toLowerCase() == normalizedEmail) {
          if (account.password == trimmedPassword) {
            return AuthResult.success(account);
          } else {
            return AuthResult.failure(
              'كلمة المرور غير صحيحة لهذا الحساب. يرجى المحاولة مرة أخرى.',
            );
          }
        }
      }
    }

    return AuthResult.failure(
      'بيانات الدخول غير صحيحة. يرجى استخدام أحد حسابات الاختبار المعتمدة.',
    );
  }
}
