import '../core/auth/auth_user.dart';

/// Named route constants for all 15 approved Farmer Google Stitch screens,
/// all 13 integrated Administrator screens, and the authenticated Buyer view.
abstract final class AppRoutes {
  // Authentication Screens (No Bottom Navigation Bar)
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String verifyEmail = '/verify-email';
  static const String consent = '/consent';
  static const String buyerHome = '/buyer/home';

  // Farmer Application Screens (With Farmer 5-Tab Bottom Navigation Bar)
  static const String home = '/home';
  static const String monitoring = '/monitoring';
  static const String sensorDetails = '/sensor-details';
  static const String fieldSensors = '/field-sensors';
  static const String registerSensor = '/register-sensor';
  static const String esp32Connect = '/esp32-connect';
  static const String iotSensorDetails = '/iot-sensor-details';
  static const String sensorReadingHistory = '/sensor-reading-history';
  static const String diagnosis = '/diagnosis';
  static const String diagnosisResult = '/diagnosis-result';
  static const String diagnosisHistory = '/diagnosis-history';
  static const String recommendations = '/recommendations';
  static const String myFarms = '/my-farms';
  static const String farmFields = '/farm-fields';
  static const String myProducts = '/my-products';
  static const String myAccount = '/my-account';
  static const String mySupportTickets = '/support/tickets';
  static const String supportTicketDetails = '/support/tickets/details';

  // Settings Screens (No Bottom Navigation Bar)
  static const String settings = '/settings';
  static const String generalSettings = '/general-settings';

  // Administrator Screens (With Admin 5-Tab Bottom Navigation Bar)
  static const String adminDashboard = '/admin/dashboard';
  static const String adminFarmers = '/admin/farmers';
  static const String adminDiseases = '/admin/diseases';
  static const String adminTreatments = '/admin/treatments';
  static const String adminRules = '/admin/rules';
  static const String adminContent = '/admin/content';
  static const String adminDiagnosisHistory = '/admin/diagnosis-history';
  static const String adminSystemSettings = '/admin/system-settings';
  static const String adminProducts = '/admin/products';
  static const String adminProductDetails = '/admin/product-details';
  static const String adminReports = '/admin/reports';
  static const String adminDevices = '/admin/devices';
  static const String adminAccount = '/admin/account';
  static const String adminSupportTickets = '/admin/support/tickets';

  static const Set<String> adminMainRoutes = {
    adminDashboard,
    adminProducts,
    adminReports,
    adminDevices,
    adminAccount,
  };

  static const Set<String> adminOnlyRoutes = {
    adminDashboard,
    adminFarmers,
    adminDiseases,
    adminTreatments,
    adminRules,
    adminContent,
    adminDiagnosisHistory,
    adminSystemSettings,
    adminProducts,
    adminProductDetails,
    adminReports,
    adminDevices,
    adminAccount,
    adminSupportTickets,
  };

  static const Set<String> farmerMainRoutes = {
    home,
    monitoring,
    diagnosis,
    myFarms,
    myAccount,
  };

  static const Set<String> farmerOnlyRoutes = {
    home,
    monitoring,
    sensorDetails,
    fieldSensors,
    registerSensor,
    esp32Connect,
    iotSensorDetails,
    sensorReadingHistory,
    diagnosis,
    diagnosisResult,
    diagnosisHistory,
    recommendations,
    myFarms,
    farmFields,
    myProducts,
    myAccount,
    mySupportTickets,
    supportTicketDetails,
    consent,
  };

  static bool isAdminRoute(String route) => adminOnlyRoutes.contains(route);
  static bool isAdminMainRoute(String? route) =>
      route != null && adminMainRoutes.contains(route);
  static bool isFarmerRoute(String route) => farmerOnlyRoutes.contains(route);
  static bool isFarmerMainRoute(String? route) =>
      route != null && farmerMainRoutes.contains(route);
  static bool isBuyerRoute(String route) => route == buyerHome;

  static String homeRouteForRole(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return adminDashboard;
      case UserRole.buyer:
        return buyerHome;
      case UserRole.farmer:
        return home;
    }
  }
}
