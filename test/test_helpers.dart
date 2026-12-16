import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _pathProvider = MethodChannel(
  'plugins.flutter.io/path_provider',
);

/// [HiveService.init] calls `Hive.initFlutter()`, which asks path_provider
/// for the documents folder. Tests have no such plugin, so point it at
/// [dir] instead.
void mockPathProvider(Directory dir) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pathProvider, (_) async => dir.path);
}

void clearPathProviderMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pathProvider, null);
}

const MethodChannel _notifications = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

/// The app sets up notifications in `main()`, which widget tests skip. This
/// registers the Android notifications plugin (tests run as Android) and
/// answers its calls with null: no launch notification, nothing scheduled.
void mockNotifications() {
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_notifications, (_) async => null);
}
