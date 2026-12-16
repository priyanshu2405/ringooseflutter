import 'package:flutter/cupertino.dart';

/// What the fake smartphone event looks like when it goes off. Sent to the
/// API as `kind` (`POST /fake-calls`, `PATCH /me`).
enum FakeEventType {
  call('Call', CupertinoIcons.phone_fill),
  alarm('Alarm', CupertinoIcons.alarm_fill),
  event('Event', CupertinoIcons.bell_fill);

  const FakeEventType(this.label, this.icon);

  final String label;
  final IconData icon;

  /// The API value: `call`, `alarm` or `event`.
  String get apiValue => name;

  /// Unknown or missing values are a call (the API's default).
  static FakeEventType fromApi(String? value) => FakeEventType.values
      .firstWhere((type) => type.name == value, orElse: () => call);
}
