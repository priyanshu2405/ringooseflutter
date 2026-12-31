import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import 'Presentation/Authentication/auth_screen.dart';
import 'Presentation/Authentication/verify_account_screen.dart';
import 'Presentation/Home/home_page.dart';
import 'Presentation/Onboarding/onboarding_screen.dart';
import 'Providers/theme_provider.dart';
import 'Services/fake_call_coordinator.dart';
import 'Services/links_service.dart';
import 'Services/push_service.dart';
import 'Themes/app_theme.dart';
import 'Utils/app_route_observer.dart';
import 'Utils/hive_service.dart';

/// Change this to switch the whole app between light, dark or system theme.
/// Screens wrapped in [FixedTheme] ignore it.
const ThemeMode initialThemeMode = ThemeMode.light;

/// The only orientation the app uses.
const appOrientations = [DeviceOrientation.portraitUp];

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only, like the phone's own incoming-call screen (client test
  // matrix, Dec 2026): turning the phone must not rotate or hide anything,
  // the capture preview included. The manifest and Info.plist say the same,
  // so it holds before Flutter starts too.
  await SystemChrome.setPreferredOrientations(appOrientations);
  await HiveService.init();
  await FakeCallCoordinator.instance.init();
  // Optional: stays off until the Firebase config files are in the app.
  await PushService.instance.init();
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message == null) return;

    // We split the message into 1000-character chunks
    final pattern = RegExp('.{1,1000}');
    pattern.allMatches(message).forEach((match) {
      // Use the internal 'print' which we know is now "safe"
      // because we are sending it small enough chunks.
      Zone.current.print(match.group(0)!);
    });
  };

  // Terms / Privacy links (public); cached, so no need to wait for them.
  unawaited(LinksService.refresh());

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(initialThemeMode),
      child: const RingaroosApp(),
    ),
  );
}

class RingaroosApp extends StatelessWidget {
  const RingaroosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;

    // Sizer must wrap MaterialApp so `.w`, `.h`, `` work on every screen.
    return Sizer(
      builder: (context, orientation, screenType) {
        return MaterialApp(
          title: 'Ringaroos',
          debugShowCheckedModeBanner: false,
          // Shared key so the coordinator can show the call from anywhere.
          navigatorKey: FakeCallCoordinator.navigatorKey,
          // Lets screens (e.g. Home) refresh when the user comes back.
          navigatorObservers: [appRouteObserver],
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          // The native splash (flutter_native_splash) shows until this first
          // frame is drawn, which is after Hive and notifications are ready.
          home: const _AppRoot(),
        );
      },
    );
  }
}

/// Chooses the first screen and, after the first frame, lets the coordinator
/// handle a fake call that is already due or that launched the app.
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FakeCallCoordinator.instance.handleAppLaunch();
      PushService.instance.attach();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (HiveService.accessToken.isNotEmpty) {
      final user = HiveService.userProfile;
      // Do not allow access to HomePage if the user still requires verification.
      if (user == null || user.needsVerification) {
        return const VerifyAccountScreen();
      }
      return const HomePage();
    }
    return HiveService.hasSkippedOnboarding
        ? const AuthScreen()
        : const OnboardingScreen();
  }
}
