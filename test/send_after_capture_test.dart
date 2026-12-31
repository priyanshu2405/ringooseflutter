import 'dart:async';
import 'dart:io';

import 'package:app_flutter_ringaroos/Data/core/api_functions.dart';
import 'package:app_flutter_ringaroos/Services/live_location_service.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_helpers.dart';

/// Client, 28 Dec 2026:
///  - "after the video is captured the app takes an excessive amount of time
///    to send the message or sometimes it errors out";
///  - "why is it necessary for the user to stop Live Location Sharing if
///    they initiate a new call/event?"
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('upload of the photos / video', () {
    late File video;

    setUp(() async {
      ApiFun.retryDelaysForTest = const [Duration.zero];
      video = File('${Directory.systemTemp.path}/clip_test.mp4')
        ..writeAsBytesSync(List.filled(1024, 1));
    });
    tearDown(() {
      ApiFun.retryDelaysForTest = null;
      ApiFun.resetClient();
      if (video.existsSync()) video.deleteSync();
    });

    Future<ApiResponse> upload() => ApiFun.postMultipart(
      'fake-calls/7/answered',
      fields: {'async': '1'},
      files: {
        'video': [video.path],
      },
    );

    test('is sent again after the connection dropped mid-way', () async {
      var calls = 0;
      ApiFun.client = MockClient((request) async {
        calls++;
        if (calls == 1) {
          throw http.ClientException(
            'Connection closed before full header was received',
          );
        }
        // The server already had it: a repeat says how sending is going.
        return http.Response(
          '{"alert_id":5,"already_processed":true,"dispatch_status":"sending"}',
          202,
        );
      });

      final response = await upload();

      expect(response.statusCode, 202);
      expect(calls, 2);
    });

    test('is sent again after a time-out', () async {
      var calls = 0;
      ApiFun.client = MockClient((request) async {
        calls++;
        if (calls == 1) throw TimeoutException('slow');
        return http.Response('{"alert_id":5,"dispatch_status":"sending"}', 202);
      });

      expect((await upload()).statusCode, 202);
      expect(calls, 2);
    });

    test('is sent at most twice', () async {
      var calls = 0;
      ApiFun.client = MockClient((request) async {
        calls++;
        throw http.ClientException('Connection reset by peer');
      });

      expect((await upload()).isSuccess, isFalse);
      expect(calls, 2);
    });

    test('is not sent again after a server answer', () async {
      var calls = 0;
      ApiFun.client = MockClient((request) async {
        calls++;
        return http.Response('{"message":"Service Unavailable"}', 503);
      });

      expect((await upload()).isSuccess, isFalse);
      expect(calls, 1);
    });
  });

  group('a new call while live location is shared', () {
    late Directory dir;
    final deleted = <String>[];

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('live_test');
      mockPathProvider(dir);
      GeolocatorPlatform.instance = _FakeGeolocator();
      await HiveService.init();
      await HiveService.setAccessToken('token');
      deleted.clear();
      ApiFun.client = MockClient((request) async {
        if (request.method == 'DELETE') deleted.add(request.url.path);
        return http.Response('{}', 200);
      });

      // Alert 10 is sharing.
      await LiveLocationService.instance.handleAnsweredResponse({
        'alert_id': 10,
        'tracking': _tracking(url: 'https://r.example/a'),
      });
      expect(LiveLocationService.instance.state.value?.alertId, 10);
      expect(LiveLocationService.instance.state.value?.active, isTrue);
    });

    tearDown(() async {
      await LiveLocationService.instance.clearAlert();
      ApiFun.resetClient();
      await Hive.deleteFromDisk();
      clearPathProviderMock();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    test('live location is on by default until turned off', () async {
      await HiveService.setHomeShareLiveLocation(null);
      expect(HiveService.shareLiveLocation, isTrue);
      await HiveService.setHomeShareLiveLocation(false);
      expect(HiveService.shareLiveLocation, isFalse);
    });

    test('without sharing: the earlier sharing carries on', () async {
      await LiveLocationService.instance.handleAnsweredResponse({
        'alert_id': 11,
      });

      final state = LiveLocationService.instance.state.value!;
      expect(state.alertId, 10);
      expect(state.active, isTrue);
      expect(HiveService.activeAlertId, 10);
      expect(deleted, isEmpty);
    });

    test('with sharing: follows the new alert and ends the old one', () async {
      await LiveLocationService.instance.handleAnsweredResponse({
        'alert_id': 11,
        'tracking': _tracking(url: 'https://r.example/b'),
      });
      await Future<void>.delayed(Duration.zero);

      final state = LiveLocationService.instance.state.value!;
      expect(state.alertId, 11);
      expect(state.active, isTrue);
      expect(state.url, 'https://r.example/b');
      expect(deleted.single, endsWith('/alerts/10/tracking'));
    });

    test('a repeat answer for the same alert changes nothing', () async {
      await LiveLocationService.instance.handleAnsweredResponse({
        'alert_id': 10,
        'already_processed': true,
        'tracking': _tracking(url: 'https://r.example/a'),
      });

      expect(LiveLocationService.instance.state.value?.alertId, 10);
      expect(LiveLocationService.instance.state.value?.active, isTrue);
      expect(deleted, isEmpty);
    });
  });
}

Map<String, dynamic> _tracking({required String url}) => {
  'active': true,
  'status': 'active',
  'url': url,
  'expires_at': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 2))
      .toIso8601String(),
  'duration_minutes': 120,
};

class _FakeGeolocator extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.always;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}
