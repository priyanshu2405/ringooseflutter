import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android-only device settings implemented natively in MainActivity.kt.
///
/// The channel only exists while MainActivity is alive, so it is unavailable
/// in background isolates (e.g. the AlarmManager callback). Every method
/// therefore fails safe — returning a sensible default — instead of throwing,
/// and is a no-op on iOS.
class DeviceSettings {
  const DeviceSettings._();

  static const MethodChannel _channel = MethodChannel(
    'com.ringaroos.app/device_settings',
  );

  static Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null; // Not running with MainActivity (background isolate).
    } on PlatformException catch (e) {
      debugPrint('DeviceSettings.$method failed: $e');
      return null;
    }
  }

  /// Android API level (e.g. 33 for Android 13), or 0 on iOS / on error.
  /// Used to skip permissions that a given version does not require.
  static Future<int> androidSdkInt() async {
    return await _invoke<int>('androidSdkInt') ?? 0;
  }

  /// The device's actual ringtone URI, which plays reliably as a notification
  /// sound on all Android versions. Null if unavailable.
  static Future<String?> defaultRingtoneUri() async {
    final uri = await _invoke<String>('defaultRingtoneUri');
    return (uri == null || uri.isEmpty) ? null : uri;
  }

  /// Android 14+ requires the user to allow full-screen call notifications.
  static Future<bool> canUseFullScreenIntent() async {
    return await _invoke<bool>('canUseFullScreenIntent') ?? true;
  }

  static Future<void> openFullScreenIntentSettings() async {
    await _invoke<void>('openFullScreenIntentSettings');
  }

  /// Sends the app to the background, like pressing Home (it is not closed),
  /// so Ringaroos is not left on screen after a fake call, alarm or event,
  /// after scheduling one, or after "Message Sent". iOS does not allow
  /// this, so it does nothing there.
  static Future<void> moveToBackground() async {
    await _invoke<void>('moveToBackground');
  }

  /// Android: whether Ringaroos may "Display over other apps", so the fake
  /// call / alarm opens full screen and the event reminder stays on screen
  /// while the phone is in use. True on iOS (not used there).
  static Future<bool> canDrawOverlays() async {
    if (!Platform.isAndroid) return true;
    return await _invoke<bool>('canDrawOverlays') ?? false;
  }

  /// Opens the "Display over other apps" switch for Ringaroos.
  static Future<void> openOverlaySettings() async {
    await _invoke<void>('openOverlaySettings');
  }

  /// Android: at [when], opens the fake call / alarm full screen, or shows
  /// the event's reminder box ([kind] `event`), when "Display over other
  /// apps" is allowed. [notificationId] and [payload] are the notification's,
  /// so the app handles it like the notification. Replaces an earlier one.
  static Future<void> scheduleLaunch({
    required DateTime when,
    required int notificationId,
    required String payload,
    required String kind,
    required String title,
    required String body,
  }) async {
    await _invoke<void>('scheduleLaunch', {
      'atMillis': when.millisecondsSinceEpoch,
      'notificationId': notificationId,
      'payload': payload,
      'kind': kind,
      'title': title,
      'body': body,
    });
  }

  /// Cancels [scheduleLaunch] and removes the event's reminder box.
  static Future<void> cancelLaunch() async {
    await _invoke<void>('cancelLaunch');
  }

  /// Removes the event's reminder box, if it is showing.
  static Future<void> hideEventBanner() async {
    await _invoke<void>('hideEventBanner');
  }

  /// Shows the event's reminder box now ("Notify Now"). False when it can't
  /// (not Android, or "Display over other apps" is off).
  static Future<bool> showEventBanner({
    required int notificationId,
    required String payload,
    required String title,
    required String body,
  }) async {
    return await _invoke<bool>('showEventBanner', {
          'notificationId': notificationId,
          'payload': payload,
          'title': title,
          'body': body,
        }) ??
        false;
  }

  /// Android: whether the phone is locked (the lock screen is showing).
  /// False on iOS.
  static Future<bool> isDeviceLocked() async {
    return await _invoke<bool>('isDeviceLocked') ?? false;
  }

  /// Lets the call/capture screens appear over the lock screen. Turned on
  /// natively when the fake-call notification opens the app; turned off
  /// here when the call ends.
  static Future<void> setShowOverLockScreen(bool show) async {
    await _invoke<void>('setShowOverLockScreen', show);
  }
}
