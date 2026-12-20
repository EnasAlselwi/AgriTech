import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/auth/auth_user.dart';
import 'core/config/app_state.dart';
import 'core/localization/app_strings.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/social_auth_provider_client.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'services/database/app_database.dart';
import 'services/network/api_client.dart';
import 'services/notifications/fcm_notification_service.dart';
import 'services/storage/secure_token_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    // Allow app startup when google-services.json / Firebase options are not
    // yet configured locally; email/password auth continues to work normally,
    // and social sign-in surfaces a clear configuration message.
    debugPrint('Firebase initialization skipped or incomplete: $e');
  }
  runApp(const MyApp(restoreSessionOnStart: true));
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.initialRoute = AppRoutes.login,
    this.initialRole,
    this.authRepository,
    this.apiClient,
    this.tokenStorage,
    this.socialIdentityClient,
    this.database,
    this.restoreSessionOnStart = false,
  });

  final String initialRoute;
  final UserRole? initialRole;
  final AuthRepository? authRepository;
  final ApiClient? apiClient;
  final TokenStorage? tokenStorage;
  final SocialIdentityClient? socialIdentityClient;
  final AppDatabase? database;
  final bool restoreSessionOnStart;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppState _appState;
  bool _showRestoreSplash = false;
  bool _restoreNetworkError = false;
  DateTime? _lastResumeSyncAtUtc;
  static const Duration _resumeSyncDebounce = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final role =
        widget.initialRole ??
        (AppRoutes.isAdminRoute(widget.initialRoute)
            ? UserRole.admin
            : (AppRoutes.isBuyerRoute(widget.initialRoute)
                  ? UserRole.buyer
                  : UserRole.farmer));
    _appState = AppState(
      initialRole: role,
      authRepository: widget.authRepository,
      apiClient: widget.apiClient,
      tokenStorage: widget.tokenStorage,
      socialIdentityClient: widget.socialIdentityClient,
      database: widget.database,
    );
    _appState.onSessionExpiredRedirect = _redirectToLoginOnExpiry;
    _appState.loadSavedPreferences();
    if (widget.restoreSessionOnStart) {
      _appState.loadReferenceData();
    }

    if (widget.restoreSessionOnStart &&
        widget.initialRoute == AppRoutes.login) {
      _showRestoreSplash = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _restoreSavedSession();
        // تهيئة مستمعي FCM في الخلفية والمقدمة بأمان دون تعطيل العمل Offline
        _appState.fcmService.initialize(
          onForegroundMessage: _showForegroundNotificationSnackBar,
          onNotificationOpened: _navigateFromNotificationPayload,
        );
      });
    }
  }

  /// عرض إشعار داخلي خفيف عند وصول رسالة FCM أثناء استخدام التطبيق في المقدمة.
  void _showForegroundNotificationSnackBar(FcmNotificationPayload payload) {
    final navContext = _navigatorKey.currentContext;
    if (!mounted || navContext == null) return;
    final messenger = ScaffoldMessenger.maybeOf(navContext);
    if (messenger == null) return;
    final label = payload.body.isNotEmpty
        ? '${payload.title}: ${payload.body}'
        : payload.title;
    messenger.showSnackBar(
      SnackBar(
        content: Text(label),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: _appState.isArabic ? 'عرض' : 'View',
          onPressed: () => _navigateFromNotificationPayload(payload),
        ),
      ),
    );
  }

  /// توجيه المستخدم للشاشة المناسبة بناءً على نوع الإشعار (`notification_type`).
  void _navigateFromNotificationPayload(FcmNotificationPayload payload) {
    if (!mounted || !_appState.isAuthenticated) return;
    final String route;
    switch (payload.notificationType) {
      case 'sensor_alert':
        route = _appState.isFarmer
            ? AppRoutes.monitoring
            : AppRoutes.homeRouteForRole(_appState.activeRole);
        break;
      case 'disease_alert':
        route = _appState.isFarmer
            ? AppRoutes.diagnosisHistory
            : AppRoutes.homeRouteForRole(_appState.activeRole);
        break;
      case 'reservation_order':
        route = _appState.isBuyer
            ? AppRoutes.buyerHome
            : (_appState.isFarmer
                ? AppRoutes.myProducts
                : AppRoutes.adminDashboard);
        break;
      default:
        route = AppRoutes.homeRouteForRole(_appState.activeRole);
    }
    _navigatorKey.currentState?.pushNamed(route);
  }

  Future<void> _restoreSavedSession() async {
    if (!_showRestoreSplash && mounted) {
      setState(() {
        _showRestoreSplash = true;
        _restoreNetworkError = false;
      });
    }
    final result = await _appState.restoreSession();
    if (!mounted) return;
    if (result.user != null) {
      if (!_appState.syncEngine.isAutoSyncRunning) {
        _appState.syncEngine.startAutoSyncMonitor();
      }
      setState(() {
        _showRestoreSplash = false;
        _restoreNetworkError = false;
      });
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.homeRouteForRole(result.user!.role),
        (route) => false,
      );
      return;
    }
    setState(() {
      _showRestoreSplash = false;
      _restoreNetworkError = result.networkError;
    });
  }

  void _redirectToLoginOnExpiry() {
    if (!mounted) return;
    _navigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  /// تسريع المزامنة عند عودة التطبيق إلى الواجهة مع فاصل أمان 5 ثوانٍ ودون حزم إضافية.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_appState.isAuthenticated ||
        _appState.syncStatus.isSyncing ||
        _appState.syncStatus.authPaused) {
      return;
    }
    final nowUtc = DateTime.now().toUtc();
    if (_lastResumeSyncAtUtc != null &&
        nowUtc.difference(_lastResumeSyncAtUtc!) < _resumeSyncDebounce) {
      return;
    }
    _lastResumeSyncAtUtc = nowUtc;
    unawaited(_appState.syncPendingNow(ignoreBackoff: false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appState.onSessionExpiredRedirect = null;
    _appState.dispose();
    super.dispose();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      notifier: _appState,
      child: AnimatedBuilder(
        animation: _appState,
        builder: (context, _) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'AgriTech',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _appState.themeMode,
            locale: Locale(_appState.languageCode),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            initialRoute: widget.initialRoute,
            routes: AppPages.routes,
            builder: (context, child) {
              final strings = AppStrings(_appState.languageCode);
              final content = child ?? const SizedBox.shrink();
              if (!_showRestoreSplash && !_restoreNetworkError) {
                return Directionality(
                  textDirection: _appState.textDirection,
                  child: content,
                );
              }
              return Directionality(
                textDirection: _appState.textDirection,
                child: Stack(
                  children: [
                    content,
                    if (_showRestoreSplash) const _SessionRestoreSplashOverlay(),
                    if (!_showRestoreSplash && _restoreNetworkError)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 24,
                        child: Material(
                          elevation: 6,
                          borderRadius: BorderRadius.circular(14),
                          color: AppColors.inverseSurface,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.wifi_off_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    strings.offlineRestoreNotice,
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _restoreSavedSession,
                                  child: Text(
                                    strings.retryLabel,
                                    style: AppTextStyles.labelMd.copyWith(
                                      color: AppColors.inversePrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  void _incrementCounter() {
    setState(() {
      // This call to setState tells the Flutter framework that something has
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
      // called again, and so nothing would appear to happen.
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          // Column is also a layout widget. It takes a list of children and
          // arranges them vertically. By default, it sizes itself to fit its
          // children horizontally, and tries to be as tall as its parent.
          //
          // Column has various properties to control how it sizes itself and
          // how it positions its children. Here we use mainAxisAlignment to
          // center the children vertically; the main axis here is the vertical
          // axis because Columns are vertical (the cross axis would be
          // horizontal).
          //
          // TRY THIS: Invoke "debug painting" (choose the "Toggle Debug Paint"
          // action in the IDE, or press "p" in the console), to see the
          // wireframe for each widget.
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ), // This trailing comma makes auto-formatting nicer for build methods.
    );
  }
}

class _SessionRestoreSplashOverlay extends StatelessWidget {
  const _SessionRestoreSplashOverlay();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: strings.textDirection,
      child: Scaffold(
        key: const Key('session_restore_splash'),
        backgroundColor: isDark
            ? AppColors.onSurface
            : AppColors.authBannerBackground,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAF5),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primaryContainer.withValues(alpha: 0.2),
                      width: 1.5,
                    ),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/icons/agritech_launcher_icon.png',
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      // أيقونة احتياطية آمنة في حال تعذّر تحميل ملف الشعار
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.eco_rounded,
                        size: 44,
                        color: AppColors.primaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'AgriTech',
                  style: AppTextStyles.headlineMd.copyWith(
                    color: isDark
                        ? AppColors.inverseOnSurface
                        : AppColors.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.isAr
                      ? 'جاري التحقق من الجلسة المحفوظة...'
                      : 'Verifying saved session...',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMd.copyWith(
                    color: isDark
                        ? AppColors.outlineVariant
                        : AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.primaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
