import 'package:flutter/material.dart';

import '../core/auth/demo_auth_service.dart';
import '../core/auth/role_guard.dart';
import '../features/admin/presentation/pages/admin_account_page.dart';
import '../features/admin/presentation/pages/admin_content_page.dart';
import '../features/admin/presentation/pages/admin_dashboard_page.dart';
import '../features/admin/presentation/pages/admin_devices_page.dart';
import '../features/admin/presentation/pages/admin_diagnosis_history_page.dart';
import '../features/admin/presentation/pages/admin_diseases_page.dart';
import '../features/admin/presentation/pages/admin_farmers_page.dart';
import '../features/admin/presentation/pages/admin_product_details_page.dart';
import '../features/admin/presentation/pages/admin_products_page.dart';
import '../features/admin/presentation/pages/admin_reports_page.dart';
import '../features/admin/presentation/pages/admin_rules_page.dart';
import '../features/admin/presentation/pages/admin_support_tickets_page.dart';
import '../features/admin/presentation/pages/admin_system_settings_page.dart';
import '../features/admin/presentation/pages/admin_treatments_page.dart';
import '../features/support/presentation/pages/my_support_tickets_page.dart';
import '../features/support/presentation/pages/support_ticket_details_page.dart';
import '../features/auth/presentation/pages/buyer_home_page.dart';
import '../features/auth/presentation/pages/email_verification_waiting_page.dart';
import '../features/auth/presentation/pages/forgot_password_page.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/pages/privacy_terms_consent_page.dart';
import '../features/auth/presentation/pages/register_page.dart';
import '../features/diagnosis/presentation/pages/diagnosis_history_page.dart';
import '../features/diagnosis/presentation/pages/diagnosis_page.dart';
import '../features/diagnosis/presentation/pages/diagnosis_result_page.dart';
import '../features/home/presentation/pages/farm_fields_page.dart';
import '../features/home/presentation/pages/home_page.dart';
import '../features/home/presentation/pages/my_farms_page.dart';
import '../features/home/presentation/pages/my_products_page.dart';
import '../features/monitoring/presentation/pages/esp32_connection_page.dart';
import '../features/monitoring/presentation/pages/field_sensor_management_page.dart';
import '../features/monitoring/presentation/pages/iot_sensor_details_page.dart';
import '../features/monitoring/presentation/pages/monitoring_page.dart';
import '../features/monitoring/presentation/pages/recommendations_page.dart';
import '../features/monitoring/presentation/pages/register_sensor_page.dart';
import '../features/monitoring/presentation/pages/sensor_details_page.dart';
import '../features/monitoring/presentation/pages/sensor_reading_history_page.dart';
import '../features/profile/presentation/pages/general_settings_page.dart';
import '../features/profile/presentation/pages/my_account_page.dart';
import '../features/profile/presentation/pages/settings_page.dart';
import 'app_routes.dart';

/// Route table mapping all 15 approved Farmer Google Stitch screens
/// and all 13 integrated Administrator screens with Role-Based Access Control.
abstract final class AppPages {
  static Map<String, WidgetBuilder> get routes => {
    // 1–3. Authentication Screens (No Bottom Navigation)
    AppRoutes.login: (context) => const LoginPage(),
    AppRoutes.register: (context) => const RegisterPage(),
    AppRoutes.forgotPassword: (context) => const ForgotPasswordPage(),
    AppRoutes.verifyEmail: (context) => const EmailVerificationWaitingPage(),
    AppRoutes.consent: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: PrivacyTermsConsentPage(),
    ),
    AppRoutes.buyerHome: (context) =>
        const RoleGuard(requiredRole: UserRole.buyer, child: BuyerHomePage()),

    // 4–13. Authenticated Farmer Screens (With Farmer 5-Tab Bottom Navigation)
    AppRoutes.home: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: HomePage()),
    AppRoutes.monitoring: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: MonitoringPage()),
    AppRoutes.sensorDetails: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: SensorDetailsPage(),
    ),
    AppRoutes.fieldSensors: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: FieldSensorManagementPage(),
    ),
    AppRoutes.registerSensor: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: RegisterSensorPage(),
    ),
    AppRoutes.esp32Connect: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: Esp32ConnectionPage(),
    ),
    AppRoutes.iotSensorDetails: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: IoTSensorDetailsPage(),
    ),
    AppRoutes.sensorReadingHistory: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: SensorReadingHistoryPage(),
    ),
    AppRoutes.diagnosis: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: DiagnosisPage()),
    AppRoutes.diagnosisResult: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: DiagnosisResultPage(),
    ),
    AppRoutes.diagnosisHistory: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: DiagnosisHistoryPage(),
    ),
    AppRoutes.recommendations: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: RecommendationsPage(),
    ),
    AppRoutes.myFarms: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: MyFarmsPage()),
    AppRoutes.farmFields: (context) => const RoleGuard(
      requiredRole: UserRole.farmer,
      child: FarmFieldsPage(),
    ),
    AppRoutes.myProducts: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: MyProductsPage()),
    AppRoutes.myAccount: (context) =>
        const RoleGuard(requiredRole: UserRole.farmer, child: MyAccountPage()),
    AppRoutes.mySupportTickets: (context) => const MySupportTicketsPage(),
    AppRoutes.supportTicketDetails: (context) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is SupportTicketDetailsArgs) {
        return SupportTicketDetailsPage(
          ticketId: args.ticketId,
          isAdmin: args.isAdmin,
        );
      }
      return const MySupportTicketsPage();
    },

    // 14–15. Settings & General Settings Screens (No Bottom Navigation)
    AppRoutes.settings: (context) => const SettingsPage(),
    AppRoutes.generalSettings: (context) => const GeneralSettingsPage(),

    // 16–28. Authenticated Administrator Screens (With Admin 5-Tab Bottom Navigation)
    AppRoutes.adminDashboard: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminDashboardPage(),
    ),
    AppRoutes.adminFarmers: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminFarmersPage(),
    ),
    AppRoutes.adminDiseases: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminDiseasesPage(),
    ),
    AppRoutes.adminTreatments: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminTreatmentsPage(),
    ),
    AppRoutes.adminRules: (context) =>
        const RoleGuard(requiredRole: UserRole.admin, child: AdminRulesPage()),
    AppRoutes.adminContent: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminContentPage(),
    ),
    AppRoutes.adminDiagnosisHistory: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminDiagnosisHistoryPage(),
    ),
    AppRoutes.adminSystemSettings: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminSystemSettingsPage(),
    ),
    AppRoutes.adminProducts: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminProductsPage(),
    ),
    AppRoutes.adminProductDetails: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminProductDetailsPage(),
    ),
    AppRoutes.adminReports: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminReportsPage(),
    ),
    AppRoutes.adminDevices: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminDevicesPage(),
    ),
    AppRoutes.adminAccount: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminAccountPage(),
    ),
    AppRoutes.adminSupportTickets: (context) => const RoleGuard(
      requiredRole: UserRole.admin,
      child: AdminSupportTicketsPage(),
    ),
  };
}
