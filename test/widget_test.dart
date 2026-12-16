import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'package:app_flutter_ringaroos/main.dart';
import 'package:app_flutter_ringaroos/Providers/theme_provider.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';

import 'test_helpers.dart';

Future<ThemeProvider> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // Real file I/O must run outside the test's fake clock, or it never ends.
  final tempDir = (await tester.runAsync(
    () => Directory.systemTemp.createTemp('hive_widget_test'),
  ))!;
  mockPathProvider(tempDir);
  mockNotifications();
  await tester.runAsync(HiveService.init);

  addTearDown(() async {
    await tester.runAsync(() async {
      await Hive.deleteFromDisk();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
    clearPathProviderMock();
  });

  final themeProvider = ThemeProvider(ThemeMode.light);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: themeProvider,
      child: const RingaroosApp(),
    ),
  );
  return themeProvider;
}

/// Skip saves to Hive (real file I/O) before opening Auth, so let that
/// finish outside the fake clock, then settle the page change.
Future<void> _tapSkip(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.text('Skip'));
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Theme mode switches app-wide', (tester) async {
    final themeProvider = await _pumpApp(tester, const Size(390, 844));
    BuildContext ctx() => tester.element(find.text('THE PROBLEM'));

    expect(Theme.of(ctx()).brightness, Brightness.light);
    themeProvider.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(Theme.of(ctx()).brightness, Brightness.dark);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
    testWidgets('Onboarding navigation without overflow at $size', (
      tester,
    ) async {
      await _pumpApp(tester, size);

      expect(find.text('THE PROBLEM'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Back'), findsNothing);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('OUR SOLUTION'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('THE PROBLEM'), findsOneWidget);
    });

    testWidgets('Skip opens Auth screen without overflow at $size', (
      tester,
    ) async {
      await _pumpApp(tester, size);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await _tapSkip(tester);

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Terms of use'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
    });

    testWidgets('Auth screens open without overflow at $size', (tester) async {
      await _pumpApp(tester, size);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await _tapSkip(tester);

      // Auth -> Sign Up -> (Log In link) -> Login
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Enter First Name'), findsOneWidget);
      await tester.ensureVisible(find.text('Log In'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log In'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In'), findsOneWidget);

      // Login -> Forgot Password -> back
      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();
      expect(find.text('Send Code'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Login -> Device Change Request
      await tester.ensureVisible(find.text('Device Change Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Device Change Request'));
      await tester.pumpAndSettle();
      expect(find.text('Device change Request'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
    });
  }
}
