import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../../Presentation/Authentication/auth_screen.dart';
import '../../Services/fake_call_coordinator.dart';
import '../../Services/live_location_service.dart';
import '../../Utils/date_formatter.dart';
import '../../Utils/hive_service.dart';
import '../constants/api_utils.dart';
import '../constants/app_messages.dart';
import 'api_constants.dart';

/// The result of every API call. Callers branch on [isSuccess] and [code]
/// (see [ApiErrorCodes]); [message] is safe to show to the user.
class ApiResponse {
  const ApiResponse({
    required this.statusCode,
    this.data,
    this.code,
    this.message = '',
    this.errors = const {},
  });

  /// HTTP status, or 0 when the request never reached the server.
  final int statusCode;

  /// The decoded JSON body (a Map or a List), or null.
  final dynamic data;

  /// Machine code such as `upgrade_required`; null on success.
  final String? code;

  /// Human message from the server (or an app fallback).
  final String message;

  /// Validation errors (422) keyed by field name.
  final Map<String, List<String>> errors;

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// First validation error for [field], to show under that input.
  String? fieldError(String field) {
    final list = errors[field];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  /// A success can still carry `upgrade_required: true` (some contacts were
  /// blocked by the plan): show the success, then offer the upgrade.
  bool get suggestsUpgrade =>
      code == ApiErrorCodes.upgradeRequired ||
      (data is Map && data['upgrade_required'] == true);

  /// 403 `monthly_limit_reached`: nothing could be sent this month.
  bool get isMonthlyLimit => code == ApiErrorCodes.monthlyLimitReached;

  /// A success where some contacts were skipped because the month's limit
  /// was used up (`limit_reached: true` with a `limit` object).
  bool get limitReached => data is Map && data['limit_reached'] == true;

  /// The monthly-limit text: the server's message (from `limit` on a 200,
  /// from the body on a 403), else [monthlyLimitText] with `resets_at`.
  String get monthlyLimitMessage {
    final body = data is Map ? data as Map : const {};
    final rawLimit = body['limit'];
    final limit = rawLimit is Map ? rawLimit : body;
    final text = limit['message']?.toString() ?? (isSuccess ? '' : message);
    if (text.trim().isNotEmpty) return text;
    final resetsAt = limit['resets_at'];
    return monthlyLimitText(
      resetsAt is String ? DateTime.tryParse(resetsAt) : null,
    );
  }

  /// App fallback when the server sends no message.
  static String monthlyLimitText([DateTime? resetsAt]) {
    final reset = resetsAt == null
        ? ''
        : ' It resets on ${DateFormatter.date(resetsAt)}.';
    return "You have used this month's alert limit for your plan.$reset";
  }
}

class ApiFun {
  ApiFun._();

  /// The whole request, reply included (not only until the first byte).
  static const Duration _timeout = Duration(seconds: 30);
  static const Duration _uploadTimeout = Duration(minutes: 2);

  /// Waits before the automatic retries ([_shouldRetry]).
  static const List<Duration> _retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 3),
  ];

  /// One connection pool for the whole app, so each request does not open a
  /// new secure connection (slow and fragile on mobile data). Connections
  /// idle longer than the server keeps them open are not reused: reusing one
  /// the server has closed fails the request.
  static http.Client _client = _newClient();

  static http.Client _newClient() => IOClient(
    HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 4),
  );

  /// Set by tests: uploads then go through [_client] too.
  static bool _clientReplaced = false;

  /// Tests replace the network.
  @visibleForTesting
  static set client(http.Client value) {
    _client = value;
    _clientReplaced = true;
  }

  @visibleForTesting
  static void resetClient() {
    _client = _newClient();
    _clientReplaced = false;
  }

  /// Tests shorten the waits between retries.
  @visibleForTesting
  static List<Duration>? retryDelaysForTest;

  /// The app's single navigator key (shared with the fake-call coordinator).
  static GlobalKey<NavigatorState> get _navigatorKey =>
      FakeCallCoordinator.navigatorKey;

  // ---------------------------------------------------------------------------
  // Public helpers
  // ---------------------------------------------------------------------------

  /// [quiet]: no "No internet" snackbar, for calls the user didn't start
  /// (e.g. checking an alert's status every few seconds).
  static Future<ApiResponse> get(String endpoint, {bool quiet = false}) =>
      _send(ApiMethods.get, endpoint, quiet: quiet);

  static Future<ApiResponse> post(
    String endpoint, [
    Map<String, dynamic>? body,
  ]) => _send(ApiMethods.post, endpoint, body: body);

  /// A POST the user didn't start (e.g. registering the push token): no
  /// "No internet" snackbar.
  static Future<ApiResponse> postQuiet(
    String endpoint,
    Map<String, dynamic> body,
  ) => _send(ApiMethods.post, endpoint, body: body, quiet: true);

  static Future<ApiResponse> put(String endpoint, Map<String, dynamic> body) =>
      _send(ApiMethods.put, endpoint, body: body);

  /// Send only the fields that changed (e.g. `PATCH /me`).
  static Future<ApiResponse> patch(
    String endpoint,
    Map<String, dynamic> body,
  ) => _send(ApiMethods.patch, endpoint, body: body);

  static Future<ApiResponse> delete(
    String endpoint, [
    Map<String, dynamic>? body,
  ]) => _send(ApiMethods.delete, endpoint, body: body);

  /// [delete] in the background: no message on screen if it fails.
  static Future<ApiResponse> deleteQuietly(String endpoint) =>
      _send(ApiMethods.delete, endpoint, quiet: true);

  /// `multipart/form-data` POST, used by `POST /fake-calls/{id}/answered`.
  /// [files] maps a field name (`photos[]` or `video`) to local file paths;
  /// the same field may repeat, e.g. three `photos[]`.
  static Future<ApiResponse> postMultipart(
    String endpoint, {
    Map<String, String> fields = const {},
    Map<String, List<String>> files = const {},
  }) async {
    const method = '${ApiMethods.post} (multipart)';
    _logRequest(method, endpoint, {...fields, 'files': files});
    Future<http.BaseRequest> build() async {
      final request = http.MultipartRequest(ApiMethods.post, _uri(endpoint))
        ..headers.addAll(_headers(hasJsonBody: false))
        ..fields.addAll(fields);
      for (final entry in files.entries) {
        for (final path in entry.value) {
          request.files.add(await http.MultipartFile.fromPath(entry.key, path));
        }
      }
      return request;
    }

    // Each upload gets a new connection (as before 22 Dec): a pooled one
    // the server has quietly closed fails a large upload half-way.
    //
    // Sent again once after any network failure or time-out, not only when
    // nothing reached the server: the server never sends an alert twice and
    // answers a repeat with how sending is going (`already_processed`).
    final client = _clientReplaced ? _client : _newClient();
    try {
      return await _run(
        method,
        endpoint,
        build,
        timeout: _uploadTimeout,
        retryAfterReply: true,
        retryBusy: false,
        maxRetries: 1,
        client: client,
      );
    } finally {
      if (!_clientReplaced) client.close();
    }
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  static Uri _uri(String endpoint) =>
      Uri.parse(ApiConstants.baseUrl + endpoint);

  /// `Accept` always (otherwise some errors come back as web pages),
  /// `Content-Type` only with a JSON body, `Authorization` when signed in.
  static Map<String, String> _headers({required bool hasJsonBody}) {
    // The signed-in user's token, saved by sign-in / sign-up.
    final token = HiveService.accessToken;
    return {
      'Accept': 'application/json',
      if (hasJsonBody) 'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<ApiResponse> _send(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    bool quiet = false,
  }) async {
    _logRequest(method, endpoint, body);
    Future<http.BaseRequest> build() async {
      final request = http.Request(method, _uri(endpoint))
        ..headers.addAll(_headers(hasJsonBody: body != null));
      if (body != null) request.body = jsonEncode(body);
      return request;
    }

    // Reading (GET) is retried after any network failure or a busy server;
    // anything that changes data only when the request never reached the
    // server, so it can't happen twice.
    return _run(
      method,
      endpoint,
      build,
      timeout: _timeout,
      retryAfterReply: method == ApiMethods.get,
      maxRetries: _retryDelays.length,
      quiet: quiet,
    );
  }

  /// Sends the request from [build] (built again for each try) with an
  /// overall [timeout], retrying per [_shouldRetry].
  static Future<ApiResponse> _run(
    String method,
    String endpoint,
    Future<http.BaseRequest> Function() build, {
    required Duration timeout,
    required bool retryAfterReply,
    required int maxRetries,
    bool retryBusy = true,
    bool quiet = false,
    http.Client? client,
  }) async {
    final delays = retryDelaysForTest ?? _retryDelays;
    for (var attempt = 0; ; attempt++) {
      final canRetry = attempt < maxRetries;
      try {
        final request = await build();
        final response = await (client ?? _client)
            .send(request)
            .then(http.Response.fromStream)
            .timeout(timeout);
        if (canRetry &&
            retryAfterReply &&
            retryBusy &&
            _isBusy(response.statusCode)) {
          debugPrint(
            '---- API ⟳ $method $endpoint [${response.statusCode}], retrying',
          );
          await Future<void>.delayed(delays[attempt % delays.length]);
          continue;
        }
        return _handleResponse(method, endpoint, response);
      } catch (e) {
        if (canRetry && _shouldRetry(e, retryAfterReply: retryAfterReply)) {
          debugPrint('---- API ⟳ $method $endpoint error: $e, retrying');
          await Future<void>.delayed(delays[attempt % delays.length]);
          continue;
        }
        return _handleFailure(method, endpoint, e, quiet: quiet);
      }
    }
  }

  /// 502 / 503 / 504: the server (or the host in front of it) is busy for
  /// a moment.
  static bool _isBusy(int status) =>
      status == 502 || status == 503 || status == 504;

  /// Whether a failed try is sent again. [retryAfterReply] (reading): any
  /// network failure or timeout. Otherwise only when the request could not
  /// have reached the server: the address could not be looked up or the
  /// connection could not be opened.
  static bool _shouldRetry(Object error, {required bool retryAfterReply}) {
    if (retryAfterReply) {
      return error is SocketException ||
          error is http.ClientException ||
          error is TimeoutException ||
          error is HandshakeException;
    }
    return isConnectFailure(error);
  }

  /// The connection was never made (no network, DNS failure, refused,
  /// unreachable), so nothing was sent.
  @visibleForTesting
  static bool isConnectFailure(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('failed host lookup') ||
        text.contains('no address associated') ||
        text.contains('connection refused') ||
        text.contains('network is unreachable') ||
        text.contains('connection failed') ||
        (error is SocketException &&
            text.contains('connection timed out') &&
            !text.contains('read'));
  }

  /// Debug-only log of the request, e.g.
  /// `---- API ➜ POST emergency-contacts body: {...}`. The body is printed
  /// only when there is one (POST, PUT, PATCH); passwords are masked.
  static void _logRequest(
    String method,
    String endpoint,
    Map<String, dynamic>? body,
  ) {
    if (!kDebugMode) return;
    final masked = body?.map(
      (key, value) =>
          MapEntry(key, key.contains('password') ? '••••••' : value),
    );
    debugPrint(
      '---- API ➜ $method $endpoint'
      '${masked == null ? '' : ' body: ${jsonEncode(masked)}'}',
    );
  }

  static ApiResponse _handleResponse(
    String method,
    String endpoint,
    http.Response response,
  ) {
    final status = response.statusCode;
    if (kDebugMode) {
      debugPrint('---- API ⬅ $method $endpoint [$status]: ${response.body}');
    }

    dynamic data;
    try {
      data = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      // Not JSON (e.g. a proxy error page).
      return ApiResponse(
        statusCode: status,
        code: status >= 500
            ? ApiErrorCodes.serverError
            : ApiErrorCodes.invalidResponse,
        message: AppMessages.somethingWentWrongTxt,
      );
    }

    final map = data is Map ? data : const {};
    final isSuccess = status >= 200 && status < 300;
    final code = isSuccess ? null : map['code']?.toString();
    final serverMessage = map['message']?.toString();

    final result = ApiResponse(
      statusCode: status,
      data: data,
      code: code,
      message:
          serverMessage ?? (isSuccess ? '' : AppMessages.somethingWentWrongTxt),
      errors: _parseErrors(map['errors']),
    );

    // The only case handled globally: the token is no longer valid.
    if (status == 401 || code == ApiErrorCodes.unauthenticated) {
      _logout();
    }
    return result;
  }

  static ApiResponse _handleFailure(
    String method,
    String endpoint,
    Object error, {
    bool quiet = false,
  }) {
    debugPrint('---- API ⬅ $method $endpoint error: $error');
    // The phone has no network (or can't find the server).
    if (isConnectFailure(error) &&
        (error.toString().toLowerCase().contains('host lookup') ||
            error.toString().toLowerCase().contains('unreachable') ||
            error.toString().toLowerCase().contains('no address'))) {
      if (!quiet) _showMessage(AppMessages.noInternetTxt);
      return const ApiResponse(
        statusCode: 0,
        code: ApiErrorCodes.noInternet,
        message: AppMessages.noInternetTxt,
      );
    }
    // Online, but the server couldn't be reached or dropped the connection.
    if (error is SocketException ||
        error is http.ClientException ||
        error is HandshakeException) {
      if (!quiet) _showMessage(AppMessages.serverUnreachableTxt);
      return const ApiResponse(
        statusCode: 0,
        code: ApiErrorCodes.noInternet,
        message: AppMessages.serverUnreachableTxt,
      );
    }
    if (error is TimeoutException) {
      return const ApiResponse(
        statusCode: 0,
        code: ApiErrorCodes.timeout,
        message: AppMessages.timeoutTxt,
      );
    }
    return const ApiResponse(
      statusCode: 0,
      code: ApiErrorCodes.invalidResponse,
      message: AppMessages.somethingWentWrongTxt,
    );
  }

  static Map<String, List<String>> _parseErrors(dynamic raw) {
    if (raw is! Map) return const {};
    return raw.map(
      (key, value) => MapEntry(
        key.toString(),
        value is List
            ? value.map((e) => e.toString()).toList()
            : [value.toString()],
      ),
    );
  }

  /// Clears the stored token and returns to the sign-in entry screen.
  static Future<void> _logout() async {
    await HiveService.setAccessToken(null);
    await LiveLocationService.instance.clearAlert();
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  static void _showMessage(String message) {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
