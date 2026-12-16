import 'dart:io';
import 'dart:math';

import 'package:app_flutter_ringaroos/Data/models/fake_event_type.dart';
import 'package:app_flutter_ringaroos/Presentation/Call/capture_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/custom_message_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/fake_event_names_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Services/alert_dispatch_tracker.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_coordinator.dart';
import 'package:app_flutter_ringaroos/Services/fake_event_names.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sizer/sizer.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'test_helpers.dart';

/// The client's feedback of 14 Dec 2026: event names, the auto-closing
/// "Message Sent", plain reasons and the custom message field.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget app(Widget child) => Sizer(
    builder: (_, _, _) => MaterialApp(theme: AppTheme.light, home: child),
  );

  group('FakeEventNames', () {
    test('defaults', () {
      expect(FakeEventNames.alarmLabelFor(null), 'Wake up');
      expect(FakeEventNames.eventFor(null).title, 'Team Meeting');
      expect(
        FakeEventNames.eventFor('  ').body,
        'Starts in 5 minutes · Conference Room B',
      );
    });

    test('a preset event keeps its own line; own text gets a plain one', () {
      expect(
        FakeEventNames.eventFor('Pick up the kids').body,
        'School gate · in 10 minutes',
      );
      final own = FakeEventNames.eventFor(' Book club ');
      expect(own.title, 'Book club');
      expect(own.body, FakeEventNames.customEventBody);
      expect(FakeEventNames.alarmLabelFor(' Gym class '), 'Gym class');
    });

    test('random picks from the presets', () {
      final rng = Random(1);
      for (var i = 0; i < 20; i++) {
        expect(
          FakeEventNames.alarmPresets,
          contains(
            FakeEventNames.alarmLabelFor(FakeEventNames.random, rng: rng),
          ),
        );
        expect(
          FakeEventNames.eventPresets.map((p) => p.title),
          contains(
            FakeEventNames.eventFor(FakeEventNames.random, rng: rng).title,
          ),
        );
      }
    });

    test('encode / decode', () {
      const label = FakeEventPreset('Dentist', 'In 15 minutes');
      final back = FakeEventNames.decode(FakeEventNames.encode(label))!;
      expect(back.title, 'Dentist');
      expect(back.body, 'In 15 minutes');
      expect(FakeEventNames.decode(null), isNull);
    });
  });

  group('alert result reasons', () {
    test("the server's own reasons are kept without 'Not sent:'", () {
      expect(
        AlertDispatchTracker.reasonFor(
          "Not sent: this contact's phone number has not been confirmed yet.",
        ),
        "this contact's phone number has not been confirmed yet.",
      );
    });

    test('provider errors are not shown to the user', () {
      for (final detail in [
        'Meta WhatsApp error: API access blocked.',
        'Twilio error: {"code":21211}',
        'Sms failed: timeout',
        null,
      ]) {
        expect(
          AlertDispatchTracker.reasonFor(detail),
          'the message could not be delivered right now.',
        );
      }
    });
  });

  test('success messages show for 5 seconds', () {
    expect(AppBottomSheet.successShownFor, const Duration(seconds: 5));
    expect(CaptureScreen.messageSentShownFor, const Duration(seconds: 5));
  });

  group('AppBottomSheet autoCloseAfter', () {
    testWidgets('closes by itself and runs the OK action', (tester) async {
      var ok = 0;
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => AppBottomSheet.show(
                context: context,
                title: 'Message Sent',
                autoCloseAfter: const Duration(seconds: 3),
                onPrimaryPressed: () {
                  ok++;
                  Navigator.of(context).pop();
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Message Sent'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Message Sent'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Message Sent'), findsNothing);
      expect(ok, 1);
    });

    testWidgets('does nothing once OK was tapped', (tester) async {
      var ok = 0;
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => AppBottomSheet.show(
                context: context,
                title: 'Message Sent',
                autoCloseAfter: const Duration(seconds: 3),
                onPrimaryPressed: () {
                  ok++;
                  Navigator.of(context).pop();
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(ok, 1);
      expect(find.text('open'), findsOneWidget);
    });
  });

  testWidgets('custom message text is not hidden by the theme fill', (
    tester,
  ) async {
    await tester.pumpWidget(app(const CustomMessageScreen(isDarkMode: true)));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.filled, isFalse);
  });

  group('with Hive', () {
    late Directory dir;
    final scheduled = <Map<Object?, Object?>>[];

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('gordon_test');
      mockPathProvider(dir);
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async {
              if (call.method == 'zonedSchedule') {
                scheduled.add(call.arguments as Map<Object?, Object?>);
              }
              return null;
            },
          );
      tz_data.initializeTimeZones();
      scheduled.clear();
      await HiveService.init();
      await HiveService.setAccessToken('token');
    });

    tearDown(() async {
      await FakeCallCoordinator.instance.cancel();
      await Hive.deleteFromDisk();
      clearPathProviderMock();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('a scheduled alarm uses the chosen label and keeps it', () async {
      await HiveService.setAlarmLabelChoice('Gym class');
      await FakeCallCoordinator.instance.schedule(
        delay: const Duration(minutes: 5),
        fakeCallId: 4,
        kind: FakeEventType.alarm,
      );

      expect(scheduled.single['title'], 'Alarm');
      expect(scheduled.single['body'], 'Gym class');
      expect(
        FakeEventNames.decode(HiveService.scheduledCallLabel)!.body,
        'Gym class',
      );

      await FakeCallCoordinator.instance.cancel();
      expect(HiveService.scheduledCallLabel, isNull);
    });

    test('a scheduled event uses the chosen title and its line', () async {
      await HiveService.setEventTitleChoice("Doctor's Appointment");
      await FakeCallCoordinator.instance.schedule(
        delay: const Duration(minutes: 5),
        fakeCallId: 5,
        kind: FakeEventType.event,
      );

      expect(scheduled.single['title'], "Doctor's Appointment");
      expect(scheduled.single['body'], 'Starts in 15 minutes');
    });
  });

  group('names screen', () {
    late Directory dir;

    // Hive is opened and removed outside the widget tests; their writes
    // need the real clock (runAsync).
    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('names_test');
      mockPathProvider(dir);
      await HiveService.init();
    });

    // Not closed: a write made under the test clock never lets the box
    // close. Each test file runs on its own, so only the folder is removed.
    tearDownAll(() async {
      clearPathProviderMock();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    /// Opens the screen on top of a home page, as from Settings (Save goes
    /// back to it).
    Future<void> openScreen(WidgetTester tester) async {
      await tester.pumpWidget(app(const Text('settings')));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const FakeEventNamesScreen(),
            ),
          );
      await tester.pumpAndSettle();
    }

    Future<void> tapTile(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      // Not pumpAndSettle: a focused field's blinking cursor never settles.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(finder);
      await tester.pump();
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.text('Save'));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    }

    testWidgets('saves a random choice and own text', (tester) async {
      await openScreen(tester);
      // Alarm: a different one each time (the first such tile).
      await tapTile(tester, find.text('A different one each time').first);
      // Event: my own name.
      await tapTile(tester, find.text('My own name').last);
      await tester.enterText(find.byType(TextField), 'Book club');
      await save(tester);

      expect(find.text('Name Missing'), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('settings'), findsOneWidget);
      expect(HiveService.alarmLabelChoice, FakeEventNames.random);
      expect(HiveService.eventTitleChoice, 'Book club');
    });

    testWidgets('own name left empty is not saved', (tester) async {
      final before = HiveService.alarmLabelChoice;
      await openScreen(tester);
      await tapTile(tester, find.text('My own name').first);
      await save(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Name Missing'), findsOneWidget);
      expect(HiveService.alarmLabelChoice, before);
    });
  });
}
