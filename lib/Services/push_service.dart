import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/push_fake_call.dart';
import '../Presentation/Settings/current_plan_screen.dart';
import '../Utils/hive_service.dart';
import 'alert_dispatch_tracker.dart';
import 'fake_call_coordinator.dart';
import 'fake_call_notifications.dart';
import 'fake_event_names.dart';

/// The push types the server sends (backend: `FcmPushGateway` and the
/// services that call it).
abstract final class PushTypes {
  /// A scheduled call is due. Data only: the app decides whether to ring.
  static const String fakeCall = 'fake_call';

  /// Sending an alert to the contacts finished (`alert_id`).
  static const String alertResult = 'alert_result';

  static const String renewalNotice = 'renewal_notice';
  static const String renewed = 'renewed';
  static const String renewalFailed = 'renewal_failed';

  /// Sent from the admin dashboard (optional `url`).
  static const String adminMessage = 'admin_message';

  /// Plan notices: tapping one opens Current Plan.
  static const Set<String> plan = {renewalNotice, renewed, renewalFailed};
}

/// A push that arrived while the app was not on screen. Only `fake_call`
/// needs the app: it is data only, and rings the call when this phone has no
/// timer for it. Everything else is a visible notification the system shows
/// by itself; a tap on it reaches [PushService] when the app opens.
///
/// Android runs this in a separate isolate, so — like
/// [onFakeCallBackgroundResponse] — it only reads Hive (the app may have the
/// box open) and closes it again. On iOS it can run in the app's own isolate,
/// where Hive is already open and must stay open.
@pragma('vm:entry-point')
Future<void> onPushBackgroundMessage(RemoteMessage message) async {
  final call = PushFakeCall.tryParse(message.data);
  if (call == null) return;
  try {
    DartPluginRegistrant.ensureInitialized();
    final openedHere = !HiveService.isOpen;
    if (openedHere) await HiveService.init();
    try {
      if (HiveService.accessToken.isEmpty) return;
      // Already ringing / rung on this phone, another call is pending, or
      // too late: nothing to do.
      if (HiveService.knowsFakeCall(call.id)) return;
      if (HiveService.scheduledCallAt != null) return;
      final now = DateTime.now();
      if (call.isMissed(now)) return;

      final notifications = FakeCallNotifications.instance;
      await notifications.initForBackground();
      // Reads the chosen ringtone from Hive, so before closing it.
      await notifications.schedule(
        when: call.ringAt(now),
        kind: call.kind,
        fakeCallId: call.id,
        label: FakeEventNames.labelFor(call.kind, callerName: call.callerName),
      );
    } finally {
      if (openedHere) await HiveService.close();
    }
  } catch (e) {
    debugPrint('PushService: background push failed: $e');
  }
}

/// Firebase Cloud Messaging: registers this phone with the server and
/// handles what the server pushes.
///
/// Push is optional: until the client's `google-services.json` /
/// `GoogleService-Info.plist` are in the app, Firebase can't start, [init]
/// leaves it off and the app works as before (its own timers and checks).
class PushService {
  PushService._();

  static final PushService instance = PushService._();

  bool _available = false;
  bool _attached = false;

  /// Firebase started (the config files are in this build).
  bool get isAvailable => _available;

  /// Before `runApp`, after Hive.
  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(onPushBackgroundMessage);
      // iOS: don't show a push over the open app; [_onForegroundMessage]
      // decides what to show (Android never shows them then).
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: false,
            badge: false,
            sound: false,
          );
      _available = true;
    } catch (e) {
      debugPrint('PushService: Firebase is not set up, push is off ($e)');
    }
  }

  /// After the first frame: listens for pushes, and handles the push whose
  /// notification was tapped to open the app.
  Future<void> attach() async {
    if (!_available || _attached) return;
    _attached = true;
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    // ignore: deprecated_member_use (see [syncToken])
    FirebaseMessaging.instance.onTokenRefresh.listen(_sendToken);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _open(initial.data);
    } catch (e) {
      debugPrint('PushService: initial message failed: $e');
    }
  }

  /// Signed in and verified (Home opened): sends this phone's token to
  /// `POST /devices/push-token`. Sent on every start, which also tells the
  /// server the phone is still in use; a new token is sent when Firebase
  /// changes it ([attach]).
  Future<void> syncToken() async {
    if (!_available || HiveService.accessToken.isEmpty) return;
    try {
      if (Platform.isIOS && !await _hasApnsToken()) return;
      // The server sends to FCM registration tokens (FCM v1 `message.token`).
      // firebase_messaging 17 deprecates getToken in favour of
      // register()/onRegistered, which give an installation id for a
      // different "direct send" API the server doesn't use. Move both sides
      // together if that is ever wanted.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _sendToken(token);
    } catch (e) {
      debugPrint('PushService: could not get the push token: $e');
    }
  }

  /// iOS hands out a Firebase token only after Apple has registered the
  /// phone, which can take a moment after start. Without the Push
  /// Notifications capability it never happens.
  Future<bool> _hasApnsToken() async {
    for (var i = 0; i < 5; i++) {
      if (await FirebaseMessaging.instance.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    debugPrint('PushService: no APNs token (is Push Notifications enabled?)');
    return false;
  }

  Future<void> _sendToken(String token) async {
    if (HiveService.accessToken.isEmpty) return;
    final response = await ApiFun.postQuiet(ApiConstants.devicesPushToken, {
      'token': token,
      'platform': Platform.isIOS ? 'ios' : 'android',
    });
    if (response.isSuccess) await HiveService.setPushToken(token);
  }

  /// After log out / account deletion. `POST /logout` already removed the
  /// token on the server; deleting it on the phone as well means a phone
  /// that is signed out gets nothing, even if that request never arrived
  /// (Firebase then reports the old token as gone and the server drops it).
  Future<void> signOut() async {
    if (!_available) return;
    try {
      // ignore: deprecated_member_use (pairs with getToken, see [syncToken])
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('PushService: could not delete the push token: $e');
    }
  }

  // --- Receiving ------------------------------------------------------------

  void _onForegroundMessage(RemoteMessage message) {
    final data = message.data;
    switch (data['type']) {
      case PushTypes.fakeCall:
        final call = PushFakeCall.tryParse(data);
        if (call != null) {
          unawaited(FakeCallCoordinator.instance.ringFromPush(call));
        }
      case PushTypes.alertResult:
        // The tracker shows the result once (in the app) and forgets it.
        final id = int.tryParse('${data['alert_id'] ?? ''}');
        if (id != null) AlertDispatchTracker.instance.onPushResult(id);
      default:
        final notification = message.notification;
        if (notification == null) return;
        unawaited(
          FakeCallNotifications.instance.showUpdate(
            id: notificationIdFor(data),
            title: notification.title ?? 'Ringaroos',
            body: notification.body ?? '',
            payload: jsonEncode(data),
          ),
        );
    }
  }

  /// A tap on a notification the app posted for a push ([_onForegroundMessage]).
  void openFromNotificationPayload(String payload) {
    try {
      final json = jsonDecode(
        payload.substring(FakeCallNotifications.pushPayloadPrefix.length),
      );
      if (json is Map<String, dynamic>) _open(json);
    } catch (e) {
      debugPrint('PushService: bad notification payload: $e');
    }
  }

  /// A push's notification was tapped.
  void _open(Map<String, dynamic> data) {
    if (HiveService.accessToken.isEmpty) return;
    final type = data['type'];
    if (PushTypes.plan.contains(type)) {
      _openCurrentPlan();
    } else if (type == PushTypes.alertResult) {
      final id = int.tryParse('${data['alert_id'] ?? ''}');
      if (id != null) AlertDispatchTracker.instance.onPushResult(id);
    } else if (type == PushTypes.adminMessage) {
      final url = Uri.tryParse('${data['url'] ?? ''}');
      if (url != null && (url.scheme == 'https' || url.scheme == 'http')) {
        unawaited(launchUrl(url, mode: LaunchMode.externalApplication));
      }
    }
  }

  /// Current Plan shows the renewal date, the "Renewal payment failed" box
  /// and Update Card.
  void _openCurrentPlan() {
    final user = HiveService.userProfile;
    if (user == null || user.needsVerification) return;
    FakeCallCoordinator.navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => CurrentPlanScreen(isDarkMode: user.isDarkTheme),
      ),
    );
  }

  /// One notification per subject, like the server's collapse keys: a newer
  /// plan notice replaces the last one, each admin message has its own.
  @visibleForTesting
  static int notificationIdFor(Map<String, dynamic> data) {
    final type = data['type'];
    if (PushTypes.plan.contains(type)) return 2001;
    if (type == PushTypes.adminMessage) {
      final id = int.tryParse('${data['broadcast_id'] ?? ''}') ?? 0;
      return 2100 + id % 900;
    }
    return 2000;
  }
}
