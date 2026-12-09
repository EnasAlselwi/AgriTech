import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/auth/auth_user.dart';
import 'core/config/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/social_auth_provider_client.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';
import 'services/network/api_client.dart';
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
    this.restoreSessionOnStart = false,
  });

  final String initialRoute;
  final UserRole? initialRole;
  final AuthRepository? authRepository;
  final ApiClient? apiClient;
  final TokenStorage? tokenStorage;
  final SocialIdentityClient? socialIdentityClient;
  final bool restoreSessionOnStart;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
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
    );
    _appState.onSessionExpiredRedirect = _redirectToLoginOnExpiry;

    if (widget.restoreSessionOnStart &&
        widget.initialRoute == AppRoutes.login) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _restoreSavedSession();
      });
    }
  }

  Future<void> _restoreSavedSession() async {
    final result = await _appState.restoreSession();
    if (!mounted) return;
    if (result.user != null) {
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.homeRouteForRole(result.user!.role),
        (route) => false,
      );
    }
  }

  void _redirectToLoginOnExpiry() {
    if (!mounted) return;
    _navigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  void dispose() {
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
