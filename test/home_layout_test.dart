import 'package:app_flutter_ringaroos/Presentation/Home/widgets/fake_event_type_toggle.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/home_action_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/home_header.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/home_layout.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/home_notices.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/media_toggle.dart';
import 'package:app_flutter_ringaroos/Presentation/Home/widgets/timer_circle.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// Client, 28 Dec: Home must show every feature (Photo / Video included)
/// without scrolling, "as reflected in my original app design".
///
/// Built from the real Home widgets in the same order and with the same gaps
/// as HomePage.build, in the busiest state: a scheduled alarm AND the
/// "Share live location for your previous alert" card at once.
void main() {
  // The test font draws every letter as a full square, far wider than
  // Poppins, which would wrap labels that don't wrap on a phone. Measure
  // with the app's real font.
  setUpAll(() async {
    final poppins = FontLoader('Poppins');
    for (final w in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/Poppins-$w.ttf').readAsBytesSync();
      poppins.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await poppins.load();
  });

  Widget home({
    required bool scheduled,
    required LiveLocationCardMode card,
    ValueChanged<bool>? onMedia,
  }) {
    return Sizer(
      builder: (_, _, _) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          backgroundColor: const Color(0xFF1B1B1B),
          body: SafeArea(
            child: Builder(
              builder: (context) => HomeLayout(
                top: [
                  HomeHeader(isDarkMode: true, onThemeToggle: () {}),
                  SizedBox(height: 1.h),
                  FakeEventTypeToggle(
                    isDarkMode: true,
                    selected: FakeEventType.alarm,
                    onChanged: (_) {},
                  ),
                ],
                circle: Padding(
                  key: const Key('circle'),
                  padding: EdgeInsets.symmetric(vertical: 1.5.h),
                  child: TimerCircle(
                    isDarkMode: true,
                    inSeconds: false,
                    selectedValue: 1,
                    onChanged: (_) {},
                  ),
                ),
                bottom: [
                  Row(
                    key: const Key('buttons'),
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HomeActionButton(
                        icon: CupertinoIcons.clock,
                        label: 'Set Alarm Timer',
                        isDarkMode: true,
                        onTap: () {},
                      ),
                      SizedBox(width: 12.w),
                      HomeActionButton(
                        icon: Icons.alarm,
                        label: 'Alarm Now',
                        isDarkMode: true,
                        isPrimary: true,
                        onTap: () {},
                      ),
                    ],
                  ),
                  if (scheduled)
                    ScheduledNotice(
                      isDarkMode: true,
                      text: 'Alarm scheduled for 10:30 PM',
                      cancelTooltip: 'Cancel Scheduled Alarm',
                      onCancel: () {},
                    ),
                  SizedBox(height: 2.h),
                  LiveLocationCard(
                    isDarkMode: true,
                    mode: card,
                    selectedMinutes: 120,
                    onSelectMinutes: (_) {},
                    onStart: () {},
                    onClose: () {},
                    onShareSwitch: (_) {},
                  ),
                  SizedBox(height: 2.h),
                  MediaToggle(
                    key: const Key('media'),
                    isDarkMode: true,
                    isVideo: true,
                    onChanged: onMedia ?? (_) {},
                  ),
                  SizedBox(height: 2.h),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void setScreen(
    WidgetTester tester,
    Size size,
    EdgeInsets safe, {
    double textScale = 1,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(top: safe.top, bottom: safe.bottom);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  double scrollExtent(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .maxScrollExtent;

  // Full logical screen + system bars.
  final phones = <String, (Size, EdgeInsets)>{
    'iPhone SE 375x667': (const Size(375, 667), const EdgeInsets.only(top: 20)),
    'iPhone 15 393x852': (
      const Size(393, 852),
      const EdgeInsets.only(top: 59, bottom: 34),
    ),
    'Galaxy A 360x800, 3-button nav': (
      const Size(360, 800),
      const EdgeInsets.only(top: 24, bottom: 48),
    ),
    'Pixel 7 412x915': (
      const Size(412, 915),
      const EdgeInsets.only(top: 24, bottom: 24),
    ),
    'old Android 360x640': (
      const Size(360, 640),
      const EdgeInsets.only(top: 24),
    ),
  };

  for (final MapEntry(key: name, value: (size, safe)) in phones.entries) {
    testWidgets('$name: busiest Home fits without scrolling', (tester) async {
      setScreen(tester, size, safe);
      var tapped = false;
      await tester.pumpWidget(
        home(
          scheduled: true,
          card: LiveLocationCardMode.startForPreviousAlert,
          onMedia: (_) => tapped = true,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(scrollExtent(tester), 0, reason: 'Home must not scroll');

      final media = tester.getRect(find.byKey(const Key('media')));
      expect(media.bottom, lessThanOrEqualTo(size.height - safe.bottom + .01));
      final circle = tester.getRect(find.byKey(const Key('circle')));
      final buttons = tester.getRect(find.byKey(const Key('buttons')));
      expect(circle.bottom, lessThanOrEqualTo(buttons.top + .01));
      expect(circle.height, greaterThanOrEqualTo(HomeLayout.minCircleSize));

      // Photo is tappable right where it is (no scrolling).
      await tester.tap(find.text('Photo'));
      expect(tapped, isTrue);
    });
  }

  testWidgets('roomy phone, usual state: circle at full size', (tester) async {
    setScreen(
      tester,
      const Size(412, 915),
      const EdgeInsets.only(top: 24, bottom: 24),
    );
    await tester.pumpWidget(
      home(scheduled: false, card: LiveLocationCardMode.beforeCall),
    );
    await tester.pump();
    expect(scrollExtent(tester), 0);
    // TimerCircle is 78 % of the width when it isn't shrunk.
    final circle = tester.getRect(find.byKey(const Key('circle')));
    expect(circle.width, closeTo(412 * 0.78, 0.5));
  });

  testWidgets(
    'large text (1.3x) on a small phone scrolls rather than cutting off',
    (tester) async {
      setScreen(
        tester,
        const Size(360, 640),
        const EdgeInsets.only(top: 24),
        textScale: 1.3,
      );
      await tester.pumpWidget(
        home(scheduled: true, card: LiveLocationCardMode.startForPreviousAlert),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(scrollExtent(tester), greaterThan(0));
      await tester.dragUntilVisible(
        find.text('Photo'),
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      expect(tester.getRect(find.text('Photo')).bottom, lessThanOrEqualTo(640));
    },
  );
}
