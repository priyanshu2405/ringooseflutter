import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/fake_event_type.dart';

/// API calls for starting, answering and declining a fake call.
///
/// Methods return the raw [ApiResponse] (plus the call id where needed);
/// a fake-call model is added once the real response body is known.
class FakeCallService {
  const FakeCallService._();

  /// `POST /fake-calls`: creates the call before it rings. [kind] is what
  /// goes off: `call`, `alarm` or `event` (the alert keeps it). A [delay] makes it
  /// `scheduled`, otherwise it is `immediate`. Sent as `delay_seconds`
  /// (1–60) on iOS and `delay_minutes` (1–60) on Android, never both.
  ///
  /// 201 `{ "message": "Fake Call Scheduled" | "Fake call started",
  /// "fake_call": { "id": 12, ... } }`. Refused up front when nobody could
  /// receive the alert: 422 `no_contacts`, 422 `contacts_not_confirmed`,
  /// 403 `upgrade_required` (also 403 `verification_required`).
  ///
  /// Returns the new call's id, or null when the call failed.
  static Future<(int?, ApiResponse)> startCall({
    Duration? delay,
    required bool captureVideo,
    required FakeEventType kind,
  }) async {
    final response = await ApiFun.post(ApiConstants.fakeCalls, {
      'type': delay == null ? 'immediate' : 'scheduled',
      'kind': kind.apiValue,
      if (delay != null && Platform.isIOS) 'delay_seconds': delay.inSeconds,
      if (delay != null && !Platform.isIOS) 'delay_minutes': delay.inMinutes,
      'capture_mode': captureVideo ? 'video' : 'photo',
    });
    final data = response.data;
    final fakeCall = data is Map ? data['fake_call'] : null;
    final id = fakeCall is Map ? (fakeCall['id'] as num?)?.toInt() : null;
    return (response.isSuccess ? id : null, response);
  }

  /// `POST /fake-calls/{id}/answered` (multipart): up to 3 [photoPaths] or
  /// one [videoPath] (never both), plus the location and capture time. The
  /// server stores the files and creates the alert.
  ///
  /// Sent with `async=1`: the server answers 202 with `dispatch_status:
  /// "sending"` and the alert's id as soon as the files are stored, then
  /// messages the contacts. The result is read with `GET /alerts/{id}`
  /// ([AlertDispatchTracker]).
  ///
  /// - 202 sending; 200 "Message sent Successfully" (e.g. a retry with
  ///   `already_processed: true`; nothing sent twice).
  /// - 409 `call_declined` / `call_expired`, 422 `validation_failed`, and
  ///   (without async) 403 `upgrade_required`, 422 `no_active_contacts`,
  ///   502 `delivery_failed`.
  static Future<ApiResponse> answerCall({
    required int id,
    List<String> photoPaths = const [],
    String? videoPath,
    double? lat,
    double? lng,
    DateTime? capturedAt,
    bool? shareLiveLocation,
    int? trackingMinutes,
  }) {
    return ApiFun.postMultipart(
      ApiConstants.fakeCallAnswered(id),
      fields: {
        'async': '1',
        if (lat != null) 'lat': lat.toString(),
        if (lng != null) 'lng': lng.toString(),
        if (capturedAt != null)
          'captured_at': capturedAt.toUtc().toIso8601String(),
        if (shareLiveLocation != null)
          'share_live_location': shareLiveLocation ? '1' : '0',
        if (trackingMinutes != null)
          'tracking_minutes': trackingMinutes.toString(),
      },
      files: {
        if (videoPath != null)
          'video': [videoPath]
        else if (photoPaths.isNotEmpty)
          'photos[]': photoPaths,
      },
    );
  }

  /// `POST /fake-calls/{id}/cancel`: cancels a scheduled call before it
  /// rings. Status becomes `cancelled`; the server sends no push. 409 when
  /// the call is already over. The app must also stop its own timer.
  static Future<ApiResponse> cancelCall(int id) {
    return ApiFun.post(ApiConstants.fakeCallCancel(id));
  }

  /// `POST /fake-calls/{id}/declined` (no body): nothing is captured or
  /// sent. Declining twice is harmless.
  static Future<ApiResponse> declineCall(int id) {
    return ApiFun.post(ApiConstants.fakeCallDeclined(id));
  }

  /// [declineCall] for the notification's background isolate (Decline
  /// tapped while the app is closed). A plain request: [ApiFun] would log the
  /// user out and show messages on a 401 / no network, which can't happen
  /// outside the app. The app retries on its next start anyway.
  static Future<void> declineInBackground(int id, String token) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiConstants.baseUrl + ApiConstants.fakeCallDeclined(id)),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
      debugPrint(
        '---- API ⬅ POST ${ApiConstants.fakeCallDeclined(id)} '
        '(background) [${response.statusCode}]',
      );
    } catch (e) {
      debugPrint('FakeCallService: background decline failed: $e');
    }
  }
}
