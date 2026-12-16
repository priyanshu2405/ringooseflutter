import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/fake_event_type.dart';
import '../Data/models/user_model.dart';
import '../Utils/hive_service.dart';

/// API calls for the signed-in account (`/me`).
class UserService {
  const UserService._();

  /// `GET /me`: the signed-in account with its plan and confirmation state.
  /// Saved locally on success; the user is null on failure.
  static Future<(UserModel?, ApiResponse)> fetchMe() async {
    final response = await ApiFun.get(ApiConstants.me);
    final data = response.data;
    if (response.isSuccess && data is Map<String, dynamic>) {
      // The guide shows the user object itself; accept `{ user: {...} }` too.
      final userMap = data['user'] is Map<String, dynamic>
          ? data['user'] as Map<String, dynamic>
          : data;
      final raw = {
        ...userMap,
        if (data['verification'] is Map && userMap['verification'] == null)
          'verification': data['verification'],
        if (data['subscription'] is Map && userMap['subscription'] == null)
          'subscription': data['subscription'],
      };
      return (await saveUser(raw), response);
    }
    return (null, response);
  }

  /// `PATCH /me`: send only the fields that changed. Answers
  /// `{ "message": "Saved.", "user": {...} }`. Saved locally on success; the
  /// user is null on failure.
  static Future<(UserModel?, ApiResponse)> updateMe(
    Map<String, dynamic> fields,
  ) async {
    final response = await ApiFun.patch(ApiConstants.me, fields);
    final data = response.data;
    if (response.isSuccess &&
        data is Map<String, dynamic> &&
        data['user'] is Map<String, dynamic>) {
      return (await saveUser(data['user']), response);
    }
    return (null, response);
  }

  /// Keeps the profile locally and mirrors the settings the fake call reads
  /// offline. By default it is merged over the saved one, so the
  /// `subscription` / `verification` that only `GET /me` returns survive a
  /// `PATCH`; [replace] starts fresh (sign-in / sign-up, so nothing from a
  /// previous account is kept).
  static Future<UserModel> saveUser(
    Map<String, dynamic> raw, {
    bool replace = false,
  }) async {
    final merged = {if (!replace) ...?HiveService.userProfileJson, ...raw};
    await HiveService.setUserProfileJson(merged);

    final user = UserModel.fromJson(merged);
    await HiveService.setFakeCallerName(user.fakeCallerName ?? '');
    await HiveService.setCustomMessage(user.sosMessage ?? '');
    await HiveService.setCaptureVideo(user.capturesVideo);
    await HiveService.setSelectedRingtone(user.ringtone);
    return user;
  }

  /// The fake call's ringtone id (`classic`, …); null = the default.
  static Future<(UserModel?, ApiResponse)> updateRingtone(String? id) =>
      updateMe({'ringtone': id});

  /// Up to 60 characters; the name shown on the fake call.
  static Future<(UserModel?, ApiResponse)> updateFakeCallerName(String name) =>
      updateMe({'fake_caller_name': name});

  /// Up to 160 characters; the custom message sent in alerts.
  static Future<(UserModel?, ApiResponse)> updateSosMessage(String message) =>
      updateMe({'sos_message': message});

  /// Account default for sharing live location when sending an alert.
  static Future<(UserModel?, ApiResponse)> updateShareLiveLocation(
    bool enabled,
  ) => updateMe({'share_live_location': enabled});

  /// `day` or `night`.
  static Future<(UserModel?, ApiResponse)> updateTheme({
    required bool isDarkMode,
  }) => updateMe({'theme': isDarkMode ? 'night' : 'day'});

  /// `photo` or `video`.
  static Future<(UserModel?, ApiResponse)> updateCaptureMode({
    required bool isVideo,
  }) => updateMe({'capture_mode': isVideo ? 'video' : 'photo'});

  /// The Home mode last used: `call`, `alarm` or `event`. `GET /me` returns
  /// it so Home opens on the same mode.
  static Future<(UserModel?, ApiResponse)> updateKind(FakeEventType kind) =>
      updateMe({'kind': kind.apiValue});

  /// Sends the phone's IANA time zone (e.g. `America/Edmonton`) so alert
  /// times are shown in it. Only calls the API when the zone changed since
  /// the last successful send.
  static Future<void> syncTimezone() async {
    try {
      final timezone = (await FlutterTimezone.getLocalTimezone()).identifier;
      if (timezone.isEmpty || timezone == HiveService.syncedTimezone) return;

      final (user, _) = await updateMe({'timezone': timezone});
      if (user != null) await HiveService.setSyncedTimezone(timezone);
    } catch (e) {
      debugPrint('UserService: could not sync timezone: $e');
    }
  }
}
