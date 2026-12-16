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
