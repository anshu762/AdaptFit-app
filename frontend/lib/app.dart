import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/responsive.dart';
import 'core/theme.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/home/home_shell.dart';
import 'screens/onboarding/onboarding_flow.dart';
import 'state/auth_controller.dart';
import 'state/data_controller.dart';
import 'state/settings_controller.dart';
import 'widgets/common.dart';

/// Lets mouse and trackpad users drag-scroll on web and desktop.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

class AdaptFitApp extends StatefulWidget {
  const AdaptFitApp({super.key, this.api});

  /// Injected in tests.
  final ApiClient? api;

  @override
  State<AdaptFitApp> createState() => _AdaptFitAppState();
}

class _AdaptFitAppState extends State<AdaptFitApp> {
  late final ApiClient _api = widget.api ?? ApiClient();
  late final AuthController _auth = AuthController(_api);
  late final DataController _data = DataController(_api);
  final SettingsController _settings = SettingsController();

  @override
  void initState() {
    super.initState();
    // Clear cached data whenever the session ends, including forced sign-outs.
    _auth.addListener(() {
      if (_auth.status == AuthStatus.signedOut) _data.reset();
    });
    _settings.load();
    _auth.restore();
  }

  @override
  void dispose() {
    _auth.dispose();
    _data.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: _auth),
        ChangeNotifierProvider<DataController>.value(value: _data),
        ChangeNotifierProvider<SettingsController>.value(value: _settings),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, _) => MaterialApp(
          title: 'AdaptFit',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          theme: buildTheme(Brightness.light, highContrast: settings.highContrast),
          darkTheme: buildTheme(Brightness.dark, highContrast: settings.highContrast),
          themeMode: settings.themeMode,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(disableAnimations: mq.disableAnimations || settings.reduceMotion),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const RootGate(),
        ),
      ),
    );
  }
}

/// Chooses what to show from the session state.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    Widget page;
    String key;
    switch (auth.status) {
      case AuthStatus.unknown:
        if (auth.restoreError != null) {
          page = _OfflineScreen(message: auth.restoreError!, onRetry: auth.restore);
          key = 'offline';
        } else {
          page = const _SplashScreen();
          key = 'splash';
        }
        break;
      case AuthStatus.signedOut:
        page = const WelcomeScreen();
        key = 'welcome';
        break;
      case AuthStatus.signedIn:
        final user = auth.user!;
        if (!user.isCoach && !user.onboardingDone) {
          page = const OnboardingFlow();
          key = 'onboarding';
        } else {
          page = const HomeShell();
          key = 'home-${user.id}';
        }
        break;
    }
    return AnimatedSwitcher(
      duration: motion(context, 400),
      child: KeyedSubtree(key: ValueKey(key), child: page),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.navy, AppColors.blue]),
        ),
        child: const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AppLogo(size: 96),
            SizedBox(height: 28),
            SizedBox(height: 26, width: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}

class _OfflineScreen extends StatelessWidget {
  const _OfflineScreen({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: ErrorState(message: message, onRetry: onRetry)),
    );
  }
}
