import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../Data/models/user_model.dart';

/// Service to handle local persistent data using Hive database.
class HiveService {
  const HiveService._();

  static const String _settingsBoxName = 'app_settings';
  static const String _keyHasSkippedOnboarding = 'has_skipped_onboarding';
  static const String _keyFakeCallerName = 'fake_caller_name';
  static const String _keyScheduledCallAt = 'scheduled_call_at';
  static const String _keyScheduledCallId = 'scheduled_call_id';
  static const String _keyScheduledCallKind = 'scheduled_call_kind';
  static const String _keyPendingDeclines = 'pending_declines';
  static const String _keyPendingAlerts = 'pending_alerts';
  static const String _keyCaptureVideo = 'capture_video';
  static const String _keyBackgroundSetupShown = 'background_setup_shown';
  static const String _keyCustomMessage = 'custom_message';
  static const String _keyAccessToken = 'access_token';
  static const String _keySyncedTimezone = 'synced_timezone';
  static const String _keyPushToken = 'push_token';
  static const String _keyRecentFakeCallIds = 'recent_fake_call_ids';
  static const String _keyWhatsappOffered = 'whatsapp_offered';
  static const String _keyUserProfile = 'user_profile';
  static const String _keyTermsOfUseUrl = 'terms_of_use_url';
  static const String _keyPrivacyPolicyUrl = 'privacy_policy_url';
  static const String _keySelectedRingtone = 'selected_ringtone';
  static const String _keyTrackingMinutes = 'tracking_minutes';
  static const String _keyHomeShareLiveLocation = 'home_share_live_location';
  static const String _keyActiveAlertId = 'active_alert_id';
  static const String _keyLiveTrackingState = 'live_tracking_state';
  static const String _keyPendingLocationPoints = 'pending_location_points';
  static const String _keyAlarmLabelChoice = 'alarm_label_choice';
  static const String _keyEventTitleChoice = 'event_title_choice';
  static const String _keyScheduledCallLabel = 'scheduled_call_label';
  static const String _keyEventNowLabel = 'event_now_label';
  static const String _keyOverlayPromptedAt = 'overlay_prompted_at';
  static const String _keyContactNoticeAccepted = 'contact_notice_accepted';

  static const String _defaultMessage = 'I need urgent help';

  static Box? _settingsBox;

  /// Initializes Hive database and opens the app settings box.
  static Future<void> init() async {
    await Hive.initFlutter();
    _settingsBox = await Hive.openBox(_settingsBoxName);
  }

  /// Whether [init] has run in this isolate (and [close] has not).
  static bool get isOpen => _settingsBox?.isOpen ?? false;

  /// Closes the box. Used by the notification's background isolate, which
  /// only reads it while the app itself may have it open.
  static Future<void> close() async {
    await _settingsBox?.close();
    _settingsBox = null;
  }

  /// Returns true if the user has previously tapped the skip button in onboarding.
  static bool get hasSkippedOnboarding {
    return _settingsBox?.get(_keyHasSkippedOnboarding, defaultValue: false) ??
        false;
  }

  /// Persists the onboarding skip status in Hive database.
  static Future<void> setHasSkippedOnboarding(bool value) async {
    await _settingsBox?.put(_keyHasSkippedOnboarding, value);
  }

  /// Returns the saved fake caller name, or an empty string if none is set.
  static String get fakeCallerName {
    return _settingsBox?.get(_keyFakeCallerName, defaultValue: '') ?? '';
  }

  /// Persists the fake caller name in Hive database.
  static Future<void> setFakeCallerName(String name) async {
    await _settingsBox?.put(_keyFakeCallerName, name);
  }

  /// Settings → Alarm & Event Names: the alarm's label. Null = the default,
  /// [FakeEventNames.random] = a different preset each time, otherwise the
  /// label itself (a preset or the user's own text).
  static String? get alarmLabelChoice =>
      _settingsBox?.get(_keyAlarmLabelChoice) as String?;

  static Future<void> setAlarmLabelChoice(String? value) =>
      _putOrDelete(_keyAlarmLabelChoice, value);

  /// Settings → Alarm & Event Names: the event's title (same values as
  /// [alarmLabelChoice]).
  static String? get eventTitleChoice =>
      _settingsBox?.get(_keyEventTitleChoice) as String?;

  static Future<void> setEventTitleChoice(String? value) =>
      _putOrDelete(_keyEventTitleChoice, value);

  /// The title and text the pending scheduled call / alarm / event was
  /// posted with (`title\nbody`), so its in-app screen shows the same.
  static String? get scheduledCallLabel =>
      _settingsBox?.get(_keyScheduledCallLabel) as String?;

  static Future<void> setScheduledCallLabel(String? value) =>
      _putOrDelete(_keyScheduledCallLabel, value);

  /// The same for the "Notify Now" event reminder.
  static String? get eventNowLabel =>
      _settingsBox?.get(_keyEventNowLabel) as String?;

  static Future<void> setEventNowLabel(String? value) =>
      _putOrDelete(_keyEventNowLabel, value);

  /// When the user was last asked to allow "Display over other apps".
  static DateTime? get overlayPromptedAt {
    final value = _settingsBox?.get(_keyOverlayPromptedAt);
    return value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;
  }

  static Future<void> setOverlayPromptedAt(DateTime value) async {
    await _settingsBox?.put(
      _keyOverlayPromptedAt,
      value.millisecondsSinceEpoch,
    );
  }

  /// The user tapped "I understand" on the emergency contacts notice
  /// (contacts get messages from Ringaroos; Ringaroos isn't responsible for
  /// their response). Kept on the phone so it is asked once.
  static bool get contactNoticeAccepted =>
      _settingsBox?.get(_keyContactNoticeAccepted) == true;

  static Future<void> setContactNoticeAccepted(bool value) async {
    await _settingsBox?.put(_keyContactNoticeAccepted, value);
  }

  static Future<void> _putOrDelete(String key, String? value) async {
    if (value == null || value.isEmpty) {
      await _settingsBox?.delete(key);
    } else {
      await _settingsBox?.put(key, value);
    }
  }

  /// When the pending scheduled fake call should ring, or null if none.
  static DateTime? get scheduledCallAt {
    final millis = _settingsBox?.get(_keyScheduledCallAt) as int?;
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  static Future<void> setScheduledCallAt(DateTime? time) async {
    if (time == null) {
      await _settingsBox?.delete(_keyScheduledCallAt);
    } else {
      await _settingsBox?.put(_keyScheduledCallAt, time.millisecondsSinceEpoch);
    }
  }

  /// Server id (from `POST /fake-calls`) of the pending scheduled call, kept
  /// so it can be answered or declined even after the app was closed.
  static int? get scheduledCallId => _settingsBox?.get(_keyScheduledCallId);

  static Future<void> setScheduledCallId(int? id) async {
    if (id == null) {
      await _settingsBox?.delete(_keyScheduledCallId);
    } else {
      await _settingsBox?.put(_keyScheduledCallId, id);
    }
  }

  /// `kind` of the pending scheduled call (`call`, `alarm`, `event`): what
  /// goes off at the scheduled time. Null for a call scheduled before
  /// alarms and events existed (a call).
  static String? get scheduledCallKind =>
      _settingsBox?.get(_keyScheduledCallKind) as String?;

  static Future<void> setScheduledCallKind(String? kind) async {
    if (kind == null) {
      await _settingsBox?.delete(_keyScheduledCallKind);
    } else {
      await _settingsBox?.put(_keyScheduledCallKind, kind);
    }
  }

  /// Server ids of declined fake calls the server hasn't confirmed yet
  /// (no network, server error). Retried whenever the app opens.
  static List<int> get pendingDeclines =>
      (_settingsBox?.get(_keyPendingDeclines) as List?)?.cast<int>() ??
      const [];

  static Future<void> addPendingDecline(int id) async {
    await _settingsBox?.put(
      _keyPendingDeclines,
      {...pendingDeclines, id}.toList(),
    );
  }

  static Future<void> removePendingDecline(int id) async {
    await _settingsBox?.put(
      _keyPendingDeclines,
      pendingDeclines.where((pending) => pending != id).toList(),
    );
  }

  /// Alerts sent with `async=1` whose result the user hasn't seen yet:
  /// alert id → when it was sent. Checked again whenever the app opens.
  static Map<int, DateTime> get pendingAlerts {
    final raw = _settingsBox?.get(_keyPendingAlerts) as Map?;
    if (raw == null) return const {};
    return raw.map(
      (id, millis) => MapEntry(
        id as int,
        DateTime.fromMillisecondsSinceEpoch(millis as int),
      ),
    );
  }

  static Future<void> addPendingAlert(int id, DateTime sentAt) async {
    await _settingsBox?.put(_keyPendingAlerts, {
      for (final entry in pendingAlerts.entries)
        entry.key: entry.value.millisecondsSinceEpoch,
      id: sentAt.millisecondsSinceEpoch,
    });
  }

  static Future<void> removePendingAlert(int id) async {
    await _settingsBox?.put(_keyPendingAlerts, {
      for (final entry in pendingAlerts.entries)
        if (entry.key != id) entry.key: entry.value.millisecondsSinceEpoch,
    });
  }

  /// True when the fake call should record a video instead of photos.
  static bool get captureVideo {
    return _settingsBox?.get(_keyCaptureVideo, defaultValue: false) ?? false;
  }

  static Future<void> setCaptureVideo(bool value) async {
    await _settingsBox?.put(_keyCaptureVideo, value);
  }

  /// Whether the one-time "allow background / auto-start" prompt was shown.
  /// Android can't report the OEM auto-start state, so we only ask once.
  static bool get backgroundSetupShown {
    return _settingsBox?.get(_keyBackgroundSetupShown, defaultValue: false) ??
        false;
  }

  static Future<void> setBackgroundSetupShown(bool value) async {
    await _settingsBox?.put(_keyBackgroundSetupShown, value);
  }

  /// The user's custom emergency message (falls back to a default).
  static String get customMessage {
    final value = _settingsBox?.get(_keyCustomMessage) as String?;
    return (value == null || value.trim().isEmpty) ? _defaultMessage : value;
  }

  static Future<void> setCustomMessage(String message) async {
    await _settingsBox?.put(_keyCustomMessage, message);
  }

  /// Auth token sent with every API call (empty when logged out).
  static String get accessToken {
    return _settingsBox?.get(_keyAccessToken, defaultValue: '') ?? '';
  }

  /// The time zone last sent to the server with `PATCH /me`.
  static String? get syncedTimezone =>
      _settingsBox?.get(_keySyncedTimezone) as String?;

  static Future<void> setSyncedTimezone(String timezone) async {
    await _settingsBox?.put(_keySyncedTimezone, timezone);
  }

  /// The signed-in user's profile as last returned by `GET /me` or
  /// `PATCH /me` (raw JSON, so new server fields are kept too).
  static Map<String, dynamic>? get userProfileJson {
    final raw = _settingsBox?.get(_keyUserProfile) as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// The saved profile as a model, or null before the first `/me` call.
  static UserModel? get userProfile {
    final json = userProfileJson;
    return json == null ? null : UserModel.fromJson(json);
  }

  static Future<void> setUserProfileJson(Map<String, dynamic> json) async {
    await _settingsBox?.put(_keyUserProfile, jsonEncode(json));
  }

  /// This phone's Firebase (FCM) push token; empty until push is set up.
  static String get pushToken {
    return _settingsBox?.get(_keyPushToken, defaultValue: '') ?? '';
  }

  static Future<void> setPushToken(String token) async {
    await _settingsBox?.put(_keyPushToken, token);
  }

  /// Whether WhatsApp alerts are switched on (last seen in `GET /plans`
  /// `paid_channels`, or in the user's own plan channels). Decides whether
  /// the tour mentions WhatsApp.
  static bool get whatsappOffered =>
      _settingsBox?.get(_keyWhatsappOffered, defaultValue: false) ?? false;

  static Future<void> setWhatsappOffered(bool value) async {
    await _settingsBox?.put(_keyWhatsappOffered, value);
  }

  /// How many recent fake call ids [recentFakeCallIds] keeps.
  static const int _recentFakeCallLimit = 20;

  /// Server ids of the fake calls this phone scheduled or started itself,
  /// newest last. A `fake_call` push for one of them is ignored: the phone
  /// already rings it (or it is over), so the push must not ring it again.
  static List<int> get recentFakeCallIds {
    final raw = _settingsBox?.get(_keyRecentFakeCallIds);
    return raw is List ? raw.whereType<int>().toList() : <int>[];
  }

  static bool knowsFakeCall(int id) =>
      scheduledCallId == id || recentFakeCallIds.contains(id);

  static Future<void> rememberFakeCall(int id) async {
    final ids = recentFakeCallIds
      ..remove(id)
      ..add(id);
    final keep = ids.length > _recentFakeCallLimit
        ? ids.sublist(ids.length - _recentFakeCallLimit)
        : ids;
    await _settingsBox?.put(_keyRecentFakeCallIds, keep);
  }

  /// Terms of Use / Privacy Policy addresses from `GET /links` (null until
  /// loaded).
  static String? get termsOfUseUrl =>
      _settingsBox?.get(_keyTermsOfUseUrl) as String?;
  static String? get privacyPolicyUrl =>
      _settingsBox?.get(_keyPrivacyPolicyUrl) as String?;

  static Future<void> setLegalLinks({
    String? termsOfUse,
    String? privacyPolicy,
  }) async {
    if (termsOfUse != null) {
      await _settingsBox?.put(_keyTermsOfUseUrl, termsOfUse);
    }
    if (privacyPolicy != null) {
      await _settingsBox?.put(_keyPrivacyPolicyUrl, privacyPolicy);
    }
  }

  /// Removes every locally stored value except the onboarding flag (so a
  /// logged-out user goes to sign-in rather than onboarding) and the public
  /// Terms / Privacy links. Used on log out.
  static Future<void> clearAll() async {
    final skippedOnboarding = hasSkippedOnboarding;
    final terms = termsOfUseUrl;
    final privacy = privacyPolicyUrl;
    await _settingsBox?.clear();
    await setHasSkippedOnboarding(skippedOnboarding);
    await setLegalLinks(termsOfUse: terms, privacyPolicy: privacy);
  }

  static Future<void> setAccessToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _settingsBox?.delete(_keyAccessToken);
    } else {
      await _settingsBox?.put(_keyAccessToken, token);
    }
  }

  static String? get selectedRingtone =>
      _settingsBox?.get(_keySelectedRingtone) as String?;

  static Future<void> setSelectedRingtone(String? value) async {
    if (value == null) {
      await _settingsBox?.delete(_keySelectedRingtone);
    } else {
      await _settingsBox?.put(_keySelectedRingtone, value);
    }
  }

  /// Live-location sharing duration presets in minutes (`15`, `60`, `120`,
  /// `480`, or `720`). Defaults to `120` (2 hours).
  static const List<int> trackingMinutePresets = [15, 60, 120, 480, 720];

  static int get trackingMinutes {
    final stored = _settingsBox?.get(_keyTrackingMinutes) as int?;
    return (stored != null && trackingMinutePresets.contains(stored))
        ? stored
        : 120;
  }

  static Future<void> setTrackingMinutes(int minutes) async {
    await _settingsBox?.put(_keyTrackingMinutes, minutes);
  }

  /// Per-call live-location toggle on Home; falls back to the user's account
  /// default if not explicitly overridden.
  static bool? get homeShareLiveLocation =>
      _settingsBox?.get(_keyHomeShareLiveLocation) as bool?;

  /// Whether an alert shares live location, so the tracking link goes out in
  /// the first message. On until the user turns it off (client, Dec 2026:
  /// location must be in the initial message, not a second one).
  static bool get shareLiveLocation => homeShareLiveLocation ?? true;

  static Future<void> setHomeShareLiveLocation(bool? value) async {
    if (value == null) {
      await _settingsBox?.delete(_keyHomeShareLiveLocation);
    } else {
      await _settingsBox?.put(_keyHomeShareLiveLocation, value);
    }
  }

  /// Most recent open alert id for offering "Start sharing" / "Stop sharing"
  /// on the Home page.
  static int? get activeAlertId => _settingsBox?.get(_keyActiveAlertId) as int?;

  static Future<void> setActiveAlertId(int? id) async {
    if (id == null) {
      await _settingsBox?.delete(_keyActiveAlertId);
    } else {
      await _settingsBox?.put(_keyActiveAlertId, id);
    }
  }

  /// Persisted active live-tracking session `{alertId, active, url, expiresAt}`.
  static Map<String, dynamic>? get liveTrackingState {
    final raw = _settingsBox?.get(_keyLiveTrackingState) as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setLiveTrackingState(Map<String, dynamic>? state) async {
    if (state == null) {
      await _settingsBox?.delete(_keyLiveTrackingState);
    } else {
      await _settingsBox?.put(_keyLiveTrackingState, jsonEncode(state));
    }
  }

  /// Buffered GPS points waiting to be uploaded (used when offline).
  static List<Map<String, dynamic>> get pendingLocationPoints {
    final raw = _settingsBox?.get(_keyPendingLocationPoints) as String?;
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  static Future<void> setPendingLocationPoints(
    List<Map<String, dynamic>> points,
  ) async {
    if (points.isEmpty) {
      await _settingsBox?.delete(_keyPendingLocationPoints);
    } else {
      await _settingsBox?.put(_keyPendingLocationPoints, jsonEncode(points));
    }
  }
}
