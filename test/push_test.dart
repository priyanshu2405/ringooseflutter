import 'dart:io';

import 'package:app_flutter_ringaroos/Data/models/fake_event_type.dart';
import 'package:app_flutter_ringaroos/Data/models/push_fake_call.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_coordinator.dart';
import 'package:app_flutter_ringaroos/Services/push_service.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'test_helpers.dart';

Map<String, dynamic> _callPush({
  Object id = 7,
  String kind = 'alarm',
  String caller = 'Mom',
  required DateTime at,
}) => {
  'type': 'fake_call',
  'fake_call_id': '$id',
  'kind': kind,
  'caller_name': caller,
  'capture_mode': 'photo',
  'scheduled_at': at.toUtc().toIso8601String(),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PushFakeCall', () {
    test('reads a fake_call push', () {
      final at = DateTime.now().add(const Duration(minutes: 1));
      final call = PushFakeCall.tryParse(_callPush(at: at))!;

      expect(call.id, 7);
      expect(call.kind, FakeEventType.alarm);
      expect(call.callerName, 'Mom');
      expect(call.scheduledAt.difference(at).inSeconds, 0);
    });

    test('ignores other pushes and broken data', () {
      final at = DateTime.now();
      expect(PushFakeCall.tryParse({'type': 'alert_result'}), isNull);
      expect(PushFakeCall.tryParse(_callPush(id: 'x', at: at)), isNull);
      expect(
        PushFakeCall.tryParse(_callPush(at: at)..['scheduled_at'] = 'soon'),
        isNull,
      );
    });

    test(
      'defaults: unknown kind is a call, blank caller is "Unknown caller"',
      () {
        final call = PushFakeCall.tryParse(
          _callPush(kind: 'party', caller: ' ', at: DateTime.now()),
        )!;
        expect(call.kind, FakeEventType.call);
        expect(call.callerName, 'Unknown caller');
      },
    );

    test(
      'rings at the scheduled time, or straight away when it has passed',
      () {
        final now = DateTime(2026, 12, 11, 10);
        final early = PushFakeCall.tryParse(
          _callPush(at: now.add(const Duration(seconds: 50))),
        )!;
        final late = PushFakeCall.tryParse(
          _callPush(at: now.subtract(const Duration(seconds: 30))),
        )!;

        expect(early.ringAt(now), early.scheduledAt);
        expect(late.ringAt(now), now.add(const Duration(seconds: 2)));
        expect(late.isMissed(now), isFalse);
        expect(late.isMissed(now.add(const Duration(minutes: 3))), isTrue);
      },
    );
  });

  test('one notification per subject', () {
    expect(PushService.notificationIdFor({'type': 'renewal_failed'}), 2001);
    expect(PushService.notificationIdFor({'type': 'renewed'}), 2001);
    expect(
      PushService.notificationIdFor({
        'type': 'admin_message',
        'broadcast_id': '5',
      }),
      2105,
    );
    expect(PushService.notificationIdFor({'type': 'something_new'}), 2000);
  });

  group('with Hive', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('push_test');
      mockPathProvider(dir);
      mockNotifications();
      tz_data.initializeTimeZones();
      await HiveService.init();
      await HiveService.setAccessToken('token');
    });

    tearDown(() async {
      await FakeCallCoordinator.instance.cancel();
      await Hive.deleteFromDisk();
      clearPathProviderMock();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('remembers the last 20 fake calls', () async {
      for (var id = 1; id <= 25; id++) {
        await HiveService.rememberFakeCall(id);
      }
      await HiveService.rememberFakeCall(10); // moves to the end

      expect(HiveService.recentFakeCallIds.length, 20);
      expect(HiveService.recentFakeCallIds.last, 10);
      expect(HiveService.knowsFakeCall(25), isTrue);
      expect(HiveService.knowsFakeCall(3), isFalse);
    });

    test('a push for a call this phone scheduled is ignored', () async {
      final coordinator = FakeCallCoordinator.instance;
      await coordinator.schedule(
        delay: const Duration(minutes: 5),
        fakeCallId: 7,
        kind: FakeEventType.call,
      );
      final before = HiveService.scheduledCallAt;

      await coordinator.ringFromPush(
        PushFakeCall.tryParse(
          _callPush(at: DateTime.now().add(const Duration(seconds: 30))),
        )!,
      );

      expect(HiveService.scheduledCallId, 7);
      expect(HiveService.scheduledCallAt, before);
    });

    test('a push for a call that already rang here is ignored', () async {
      await HiveService.rememberFakeCall(7);

      await FakeCallCoordinator.instance.ringFromPush(
        PushFakeCall.tryParse(_callPush(at: DateTime.now()))!,
      );

      expect(HiveService.scheduledCallAt, isNull);
    });

    test('a push for an unknown call schedules it on the phone', () async {
      final at = DateTime.now().add(const Duration(seconds: 40));

      await FakeCallCoordinator.instance.ringFromPush(
        PushFakeCall.tryParse(_callPush(id: 9, at: at))!,
      );

      expect(HiveService.scheduledCallId, 9);
      expect(HiveService.scheduledCallKind, 'alarm');
      expect(HiveService.scheduledCallAt!.difference(at).inSeconds, 0);
      expect(HiveService.knowsFakeCall(9), isTrue);
    });

    test('a missed call is not rung from a late push', () async {
      await FakeCallCoordinator.instance.ringFromPush(
        PushFakeCall.tryParse(
          _callPush(
            id: 9,
            at: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        )!,
      );

      expect(HiveService.scheduledCallAt, isNull);
    });

    test('a different pending call is never replaced by a push', () async {
      await FakeCallCoordinator.instance.schedule(
        delay: const Duration(minutes: 5),
        fakeCallId: 3,
        kind: FakeEventType.call,
      );

      await FakeCallCoordinator.instance.ringFromPush(
        PushFakeCall.tryParse(_callPush(id: 9, at: DateTime.now()))!,
      );

      expect(HiveService.scheduledCallId, 3);
    });
  });
}
