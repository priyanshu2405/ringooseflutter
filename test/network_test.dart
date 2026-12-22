import 'dart:async';
import 'dart:io';

import 'package:app_flutter_ringaroos/Data/constants/app_messages.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Data/core/api_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The network layer: retries, time limits and honest messages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => ApiFun.retryDelaysForTest = const [Duration.zero]);
  tearDown(() {
    ApiFun.retryDelaysForTest = null;
    ApiFun.resetClient();
  });

  test('a GET is retried when the server is busy for a moment', () async {
    var calls = 0;
    ApiFun.client = MockClient((request) async {
      calls++;
      return calls < 3
          ? http.Response('busy', 503)
          : http.Response('{"ok":true}', 200);
    });

    final response = await ApiFun.get('plans', quiet: true);

    expect(response.isSuccess, isTrue);
    expect(calls, 3);
  });

  test('a GET is retried after a dropped connection', () async {
    var calls = 0;
    ApiFun.client = MockClient((request) async {
      calls++;
      if (calls == 1) {
        throw http.ClientException(
          'Connection closed before full header was received',
        );
      }
      return http.Response('{}', 200);
    });

    expect((await ApiFun.get('me', quiet: true)).isSuccess, isTrue);
    expect(calls, 2);
  });

  test('a POST is not sent twice after the server answered', () async {
    var calls = 0;
    ApiFun.client = MockClient((request) async {
      calls++;
      return http.Response('{"message":"Server Error"}', 503);
    });

    final response = await ApiFun.post('emergency-contacts', {'name': 'A'});

    expect(response.isSuccess, isFalse);
    expect(calls, 1);
  });

  test('a POST is not sent twice when the connection dropped', () async {
    var calls = 0;
    ApiFun.client = MockClient((request) async {
      calls++;
      throw http.ClientException('Connection reset by peer');
    });

    final response = await ApiFun.post('emergency-contacts', {'name': 'A'});

    expect(calls, 1);
    expect(response.code, ApiErrorCodes.noInternet);
    expect(response.message, AppMessages.serverUnreachableTxt);
  });

  test('a POST is sent again when it never reached the server', () async {
    var calls = 0;
    ApiFun.client = MockClient((request) async {
      calls++;
      if (calls == 1) {
        throw const SocketException("Failed host lookup: 'ringaroos.vads.ca'");
      }
      return http.Response('{}', 201);
    });

    expect((await ApiFun.post('emergency-contacts', {})).isSuccess, isTrue);
    expect(calls, 2);
  });

  test('no network says no internet', () async {
    ApiFun.client = MockClient((request) async {
      throw const SocketException("Failed host lookup: 'ringaroos.vads.ca'");
    });

    final response = await ApiFun.get('me', quiet: true);

    expect(response.message, AppMessages.noInternetTxt);
    expect(response.code, ApiErrorCodes.noInternet);
  });

  test('a reply that stalls does not hang forever', () async {
    ApiFun.client = MockClient.streaming((request, body) async {
      // Headers arrive, the body never does.
      final never = StreamController<List<int>>();
      return http.StreamedResponse(never.stream, 200);
    });

    await expectLater(
      ApiFun.post('fake-calls', {}).timeout(const Duration(seconds: 40)),
      completion(
        isA<ApiResponse>().having((r) => r.code, 'code', ApiErrorCodes.timeout),
      ),
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('connect failures are told apart', () {
    expect(
      ApiFun.isConnectFailure(const SocketException('Failed host lookup: x')),
      isTrue,
    );
    expect(
      ApiFun.isConnectFailure(const SocketException('Connection refused')),
      isTrue,
    );
    expect(
      ApiFun.isConnectFailure(http.ClientException('Connection reset by peer')),
      isFalse,
    );
  });
}
