import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../Presentation/Widgets/app_bottom_sheet.dart';
import '../Utils/hive_service.dart';
import 'device_settings.dart';
import 'fake_call_notifications.dart';

/// The permissions the scheduled fake call needs, checked in a version-aware
/// way. Scheduling or starting a call is blocked until every *required*
/// permission is granted.
///
/// Android versions differ:
///  - Notifications runtime permission only exists on Android 13 (API 33)+.
///  - Exact-alarm permission is relevant on Android 12 (API 31)+.
///  - Full-screen-intent approval is needed on Android 14 (API 34)+.
/// On lower versions these are granted implicitly, so we don't ask.
class CallPermissionFlow {
  const CallPermissionFlow._();

  static final FakeCallNotifications _notifications =
      FakeCallNotifications.instance;

  /// True when every required permission is already granted, so a call can be
  /// scheduled or started without prompting.
  static Future<bool> allGranted() async {
    return (await _missingSteps()).isEmpty;
  }

  /// Asks for each missing required permission, one at a time, explaining why
  /// before each native prompt. Keeps the user on the step until it is granted
  /// (or they cancel). Returns true only when all required permissions are
  /// granted. [force] = true means a cancel is treated as "try again" via a
  /// blocking dialog, used when the user explicitly tapped Set Call Timer.
  static Future<bool> run(BuildContext context, {bool force = false}) async {
    // Re-evaluate after each grant: a native prompt can change later steps
    // (e.g. notifications off also blocks the channel).
    while (true) {
      final missing = await _missingSteps();
      if (missing.isEmpty) return true;
      if (!context.mounted) return false;

      final step = missing.first;
      final granted = await _handleStep(context, step, force: force);
      if (!context.mounted) return false;

      if (!granted) {
        // Optional: the call works without it, so carry on.
        if (step.optional) continue;
        if (!force) return false;
        // Forced: explain it's mandatory, then loop to retry the same step.
        final retry = await _mandatoryDialog(context, step);
        if (retry != true) return false;
      }
    }
  }

  // --- Step model -----------------------------------------------------------

  static Future<List<_PermStep>> _missingSteps() async {
    final steps = <_PermStep>[];
    final sdk = await DeviceSettings.androidSdkInt();
    final isAndroid = Platform.isAndroid;

    // Notifications — Android 13+ (API 33) or iOS. Required.
    final notifyOk = isAndroid
        ? (sdk < 33 ? true : await _notifications.areNotificationsEnabled())
        : await Permission.notification.isGranted;
    if (!notifyOk) {
      steps.add(
        _PermStep(
          id: _PermId.notification,
          title: 'Allow Notifications',
          body:
              'Ringaroos needs to send a notification so the scheduled fake '
              'call can ring, even when the app is closed.',
        ),
      );
    }

    // Camera — all versions. Required (no capture otherwise).
    if (!await Permission.camera.isGranted) {
      steps.add(
        _PermStep(
          id: _PermId.camera,
          title: 'Allow Camera',
          body:
              'When you answer the fake call, Ringaroos takes photos or a '
              'short video to send to your emergency contacts.',
        ),
      );
    }

    // Microphone — required for the video's sound.
    if (!await Permission.microphone.isGranted) {
      steps.add(
        _PermStep(
          id: _PermId.microphone,
          title: 'Allow Microphone',
          body:
              'The short emergency video records sound along with the '
              'picture.',
        ),
      );
    }

    // Location — required so contacts get your position.
    if (!await Permission.locationWhenInUse.isGranted) {
      steps.add(
        _PermStep(
          id: _PermId.location,
          title: 'Allow Location',
          body:
              'Ringaroos shares your precise location/approximate location with your '
              'emergency contacts when you answer a fake call.',
        ),
      );
    }

    // Exact alarms — Android 12+ (API 31). Required for on-time ringing.
    if (isAndroid &&
        sdk >= 31 &&
        !await _notifications.canScheduleExactAlarms()) {
      steps.add(
        _PermStep(
          id: _PermId.exactAlarm,
          title: 'Allow Exact Alarms',
          body:
              'So the fake call rings at the exact time you set, allow '
              'Ringaroos to schedule exact alarms in the next screen.',
          opensSettings: true,
        ),
      );
    }

    // Full-screen intent — Android 14+ (API 34). Required to show the call
    // screen over the lock screen like a real call.
    if (isAndroid &&
        sdk >= 34 &&
        !await DeviceSettings.canUseFullScreenIntent()) {
      steps.add(
        _PermStep(
          id: _PermId.fullScreen,
          title: 'Allow Full-Screen Calls',
          body:
              'To make the fake call appear like a real incoming call, allow '
              'Ringaroos to show full-screen notifications in the next screen.',
          opensSettings: true,
        ),
      );
    }

    // "Display over other apps" — Android. Optional: the call / alarm then
    // opens full screen and the event reminder stays on screen even while
    // the phone is in use; without it they are notifications, as before.
    // Asked at most once a day while it is off.
    if (isAndroid && !await DeviceSettings.canDrawOverlays()) {
      final asked = HiveService.overlayPromptedAt;
      if (asked == null ||
          DateTime.now().difference(asked) >= overlayAskAgainAfter) {
        steps.add(
          _PermStep(
            id: _PermId.overlay,
            title: 'Show Calls Full Screen',
            body:
                'So the fake call and alarm fill the screen, and the event '
                'reminder stays up, even while you are using your phone: in '
                'the next screen turn on "Allow display over other apps" '
                '(or "Appear on top") for Ringaroos, then come back.',
            opensSettings: true,
            optional: true,
          ),
        );
      }
    }

    return steps;
  }

  /// How long "Not now" on "Show Calls Full Screen" lasts.
  static const Duration overlayAskAgainAfter = Duration(days: 1);

  // --- Granting -------------------------------------------------------------

  /// Shows the explanation, then runs the native request. For steps that open
  /// a system settings page, returns after the user comes back (the caller's
  /// loop re-checks whether it is now granted).
  static Future<bool> _handleStep(
    BuildContext context,
    _PermStep step, {
    required bool force,
  }) async {
    final proceed = await AppBottomSheet.show<bool>(
      context: context,
      title: step.title,
      subtitle: step.body,
      primaryButtonText: step.opensSettings ? 'Open Settings' : 'Continue',
      secondaryButtonText: force && !step.optional ? null : 'Not now',
      onPrimaryPressed: () => Navigator.of(context).pop(true),
      onSecondaryPressed: force && !step.optional
          ? null
          : () => Navigator.of(context).pop(false),
    );
    if (step.id == _PermId.overlay) {
      await HiveService.setOverlayPromptedAt(DateTime.now());
    }
    if (proceed != true) return false;

    switch (step.id) {
      case _PermId.notification:
        return _notifications.requestNotificationPermission();
      case _PermId.camera:
        return (await Permission.camera.request()).isGranted;
      case _PermId.microphone:
        return (await Permission.microphone.request()).isGranted;
      case _PermId.location:
        return (await Permission.locationWhenInUse.request()).isGranted;
      case _PermId.exactAlarm:
        await _notifications.requestExactAlarmsPermission();
        return _notifications.canScheduleExactAlarms();
      case _PermId.fullScreen:
        await DeviceSettings.openFullScreenIntentSettings();
        return DeviceSettings.canUseFullScreenIntent();
      case _PermId.overlay:
        // Waits for the user to come back from Settings, so the call is
        // scheduled with the permission they chose.
        final back = _waitForResume();
        await DeviceSettings.openOverlaySettings();
        await back;
        return true;
    }
  }

  /// Completes when the app is back in the foreground (at most
  /// [_settingsWait]).
  static Future<void> _waitForResume() {
    final done = Completer<void>();
    late final AppLifecycleListener listener;
    listener = AppLifecycleListener(
      onResume: () {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future
        .timeout(_settingsWait, onTimeout: () {})
        .whenComplete(listener.dispose);
  }

  static const Duration _settingsWait = Duration(minutes: 3);

  static Future<bool?> _mandatoryDialog(BuildContext context, _PermStep step) {
    return AppBottomSheet.show<bool>(
      context: context,
      title: 'Permission Required',
      subtitle:
          '"${step.title}" is needed to schedule a fake call. Please '
          'allow it to continue.',
      primaryButtonText: 'Try Again',
      secondaryButtonText: 'Cancel',
      titleColor: null,
      onPrimaryPressed: () => Navigator.of(context).pop(true),
      onSecondaryPressed: () => Navigator.of(context).pop(false),
    );
  }
}

enum _PermId {
  notification,
  camera,
  microphone,
  location,
  exactAlarm,
  fullScreen,
  overlay,
}

class _PermStep {
  const _PermStep({
    required this.id,
    required this.title,
    required this.body,
    this.opensSettings = false,
    this.optional = false,
  });

  final _PermId id;
  final String title;
  final String body;

  /// Whether granting it means sending the user to a system settings page
  /// (vs. an in-app runtime prompt).
  final bool opensSettings;

  /// Not needed for the call to work: "Not now" carries on.
  final bool optional;
}
