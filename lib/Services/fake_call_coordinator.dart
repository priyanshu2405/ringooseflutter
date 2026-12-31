import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../Data/core/api_functions.dart';
import '../Data/models/fake_event_type.dart';
import '../Data/models/push_fake_call.dart';
import '../Presentation/Call/capture_screen.dart';
import '../Presentation/Call/fake_alarm_screen.dart';
import '../Presentation/Call/incoming_call_screen.dart';
import '../Utils/hive_service.dart';
import 'alert_dispatch_tracker.dart';
import 'device_settings.dart';
import 'fake_call_notifications.dart';
import 'fake_call_service.dart';
import 'fake_event_names.dart';
import 'live_location_service.dart';
import 'push_service.dart';

/// Central controller for the fake call, alarm and event (`kind`).
///
/// - Call: rings; answering opens the capture step.
/// - Alarm: rings like the call on an alarm screen; Snooze and Dismiss both
///   open the capture step.
/// - Event: a reminder notification that stays on screen until it is
///   tapped (capture step) or swiped away (declined). On a locked phone it
///   opens a reminder screen over the lock screen instead
///   ([FakeAlarmScreen.event]).
///
/// The alarm's label and the event's title come from Settings → Alarm &
/// Event Names ([FakeEventNames]). When a call, alarm or event is declined,
/// the app goes to the background (Android), so Ringaroos is not left on
/// screen.
///
/// How a scheduled call / alarm reaches the user (Android and iOS):
/// - The ringing notification is scheduled with the OS, which posts it at the
///   exact time even if the app is minimised, killed or the phone is locked.
///   - Locked / asleep (Android): the call screen opens over the lock screen.
///   - In use: a ringing banner. Tapping it opens the call screen; "Answer"
///     goes straight to the capture screen; "Decline" ends it.
/// - App open on screen at that moment: a timer opens the in-app call screen
///   and removes the notification.
///
/// Navigation uses a global [navigatorKey] because calls can be triggered from
/// notification callbacks that have no widget [BuildContext].
class FakeCallCoordinator with WidgetsBindingObserver {
  FakeCallCoordinator._();

  static final FakeCallCoordinator instance = FakeCallCoordinator._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// A due call that was not answered, declined or dismissed within this time
  /// is treated as missed and not shown later.
  static const Duration _missedAfter = Duration(minutes: 2);

  /// Grace period right at the scheduled time, before the OS has posted the
  /// notification.
  static const Duration _justDue = Duration(seconds: 5);

  final FakeCallNotifications _notifications = FakeCallNotifications.instance;

  Timer? _onScreenTimer;
  bool _callInProgress = false;

  /// Scheduled calls that already rang in this session.
  final Set<int> _ranCallIds = {};

  /// Android with "Display over other apps" allowed.
  Future<bool> _canShowOwnScreen() async =>
      Platform.isAndroid && await DeviceSettings.canDrawOverlays();

  /// The ringing or capture screen is open.
  bool get isCallInProgress => _callInProgress;

  /// When the pending scheduled call rings, or null when none is pending.
  /// Home listens to it to show the "Cancel Scheduled Call" button.
  final ValueNotifier<DateTime?> scheduledCallAt = ValueNotifier(null);

  /// What the pending scheduled call is (a call when none is pending).
  FakeEventType get scheduledKind =>
      FakeEventType.fromApi(HiveService.scheduledCallKind);

  /// Stores (or clears) the pending scheduled call and notifies listeners.
  Future<void> _setScheduled(
    DateTime? when,
    int? fakeCallId, [
    FakeEventType? kind,
  ]) async {
    await HiveService.setScheduledCallAt(when);
    await HiveService.setScheduledCallId(fakeCallId);
    await HiveService.setScheduledCallKind(
      when == null ? null : kind?.apiValue,
    );
    if (when == null) {
      await HiveService.setScheduledCallLabel(null);
      // Also removes the event's reminder box.
      await DeviceSettings.cancelLaunch();
    }
    scheduledCallAt.value = when;
  }

  /// The title and text the pending scheduled call was posted with; for a
  /// call scheduled by a push while the app was closed, the current
  /// settings.
  FakeEventPreset _scheduledLabel(FakeEventType kind) =>
      FakeEventNames.decode(HiveService.scheduledCallLabel) ??
      FakeEventNames.labelFor(kind, callerName: HiveService.fakeCallerName);

  /// Call once at startup (after Hive init) before running the app.
  Future<void> init() async {
    scheduledCallAt.value = HiveService.scheduledCallAt;
    WidgetsBinding.instance.addObserver(this);
    await _notifications.init(onResponse: _onNotificationResponse);
    await LiveLocationService.instance.init();
    _restoreOnScreenTimer();
  }

  /// After the first frame: handle a launch triggered by the notification, or
  /// a call that is due.
  Future<void> handleAppLaunch() async {
    unawaited(_sendPendingDeclines());
    AlertDispatchTracker.instance.checkPending();
    unawaited(LiveLocationService.instance.syncFromServer());
    final launch = await _notifications.appLaunchResponse();
    if (launch != null) {
      _onNotificationResponse(launch);
      return;
    }
    await _showIfDue();
  }

  /// Schedules a fake call / alarm / event ([kind]) [delay] from now
  /// (minutes on Android, seconds on iOS). [fakeCallId] is the server id
  /// from `POST /fake-calls`. Returns the scheduled time.
  Future<DateTime> schedule({
    required Duration delay,
    required int fakeCallId,
    required FakeEventType kind,
  }) async {
    await cancel();
    final when = DateTime.now().add(delay);
    await _scheduleAt(
      when: when,
      fakeCallId: fakeCallId,
      kind: kind,
      callerName: HiveService.fakeCallerName,
    );
    return when;
  }

  Future<void> _scheduleAt({
    required DateTime when,
    required int fakeCallId,
    required FakeEventType kind,
    required String callerName,
  }) async {
    await HiveService.rememberFakeCall(fakeCallId);
    await _setScheduled(when, fakeCallId, kind);
    // Picked now ("a different one each time"), and kept so the in-app
    // screen shows the same as the notification.
    final label = FakeEventNames.labelFor(kind, callerName: callerName);
    await HiveService.setScheduledCallLabel(FakeEventNames.encode(label));
    // Android with "Display over other apps": the call / alarm opens full
    // screen and the event gets the app's own reminder box, even while the
    // phone is in use. The notification stays as the fallback (the event's
    // is then silent, so it isn't shown twice).
    final ownScreen = await _canShowOwnScreen();
    await _notifications.schedule(
      when: when,
      kind: kind,
      fakeCallId: fakeCallId,
      label: label,
      quietEvent: ownScreen && kind == FakeEventType.event,
    );
    if (Platform.isAndroid) {
      await DeviceSettings.scheduleLaunch(
        when: when,
        notificationId: FakeCallNotifications.callId,
        payload: FakeCallNotifications.payloadFor(kind, fakeCallId),
        kind: kind.apiValue,
        title: label.title,
        body: label.body,
      );
    }
    _startOnScreenTimer(when);
  }

  /// A `fake_call` push arrived while the app was open. The phone normally
  /// scheduled this call itself and already rings it (or it is over), so the
  /// push is ignored then; it only rings a call this phone has no timer for
  /// (e.g. the app was reinstalled after scheduling). A different call
  /// that is still pending on the phone is never replaced.
  Future<void> ringFromPush(PushFakeCall call) async {
    final now = DateTime.now();
    if (HiveService.knowsFakeCall(call.id) || call.isMissed(now)) return;
    if (HiveService.scheduledCallAt != null || _callInProgress) return;
    await _scheduleAt(
      when: call.ringAt(now),
      fakeCallId: call.id,
      kind: call.kind,
      callerName: call.callerName,
    );
  }

  /// The user cancelled the pending scheduled call: `POST /fake-calls/{id}/
  /// cancel` first, and only when the server confirms, stop the phone's own
  /// timer and notification. A 409 (the call is already over) also clears it
  /// on the phone; any other failure leaves it scheduled.
  ///
  /// A call scheduled before calls went through the API has no id; it only
  /// exists on the phone, so it is cancelled locally.
  Future<ApiResponse> cancelScheduledCall() async {
    final id = HiveService.scheduledCallId;
    if (id == null) {
      await cancel();
      return const ApiResponse(statusCode: 200);
    }
    final response = await FakeCallService.cancelCall(id);
    // 409: the call is already over on the server, so the phone must not
    // ring for it either.
    if (response.isSuccess || response.statusCode == 409) await cancel();
    return response;
  }

  /// Cancels a pending scheduled call on the phone (and removes it if it is
  /// ringing).
  Future<void> cancel() async {
    _onScreenTimer?.cancel();
    _onScreenTimer = null;
    await _notifications.cancel();
    await _setScheduled(null, null);
  }

  /// Starts [kind] at once ("Call Now" / "Alarm Now" / "Notify Now"): the
  /// incoming-call or alarm screen, or the event reminder notification
  /// (then the app goes to the background, Android).
  /// Leaves any scheduled call untouched. [fakeCallId] is the server id from
  /// `POST /fake-calls`.
  Future<void> startNow({
    required FakeEventType kind,
    required int fakeCallId,
  }) async {
    await HiveService.rememberFakeCall(fakeCallId);
    final label = FakeEventNames.labelFor(
      kind,
      callerName: HiveService.fakeCallerName,
    );
    if (kind == FakeEventType.event) {
      await HiveService.setEventNowLabel(FakeEventNames.encode(label));
      final ownScreen = await _canShowOwnScreen();
      await _notifications.showEventNow(
        fakeCallId: fakeCallId,
        label: label,
        quiet: ownScreen,
      );
      if (ownScreen) {
        await DeviceSettings.showEventBanner(
          notificationId: FakeCallNotifications.eventNowId,
          payload: FakeCallNotifications.payloadFor(kind, fakeCallId),
          title: label.title,
          body: label.body,
        );
      }
      // Notify Now: the reminder shows over whatever is on screen, not over
      // Ringaroos (Android; iOS cannot leave the app by itself).
      await DeviceSettings.moveToBackground();
      return;
    }
    await _runCall(
      kind: kind,
      answered: false,
      fakeCallId: fakeCallId,
      label: label,
    );
  }

  // --- Declining ------------------------------------------------------------

  bool _sendingDeclines = false;

  /// `POST /fake-calls/{id}/declined`. The id is kept until the server has
  /// it, so a decline that fails (no network, server error) is sent again
  /// when the app next starts or comes back. Declining twice is harmless.
  Future<void> declineCall(int id) async {
    await HiveService.addPendingDecline(id);
    await _sendPendingDeclines();
  }

  Future<void> _sendPendingDeclines() async {
    if (_sendingDeclines) return;
    _sendingDeclines = true;
    final tried = <int>{};
    // Loops so an id added while a request is running is sent too.
    while (true) {
      final next = HiveService.pendingDeclines.where(tried.add).toList();
      if (next.isEmpty) break;
      for (final id in next) {
        final response = await FakeCallService.declineCall(id);
        if (!_shouldRetry(response)) await HiveService.removePendingDecline(id);
      }
    }
    _sendingDeclines = false;
  }

  /// Retried: no network / timeout (0), 408, 429 and server errors. Any
  /// other answer is final (e.g. 409: the call is already over).
  static bool _shouldRetry(ApiResponse response) {
    final status = response.statusCode;
    return status == 0 || status == 408 || status == 429 || status >= 500;
  }

  // --- Timing ---------------------------------------------------------------

  bool get _isOnScreen =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// Only acts if the app is on screen at the scheduled time. Otherwise it
  /// does nothing and the OS notification handles the call — it must never
  /// cancel the ringing notification from the background.
  void _startOnScreenTimer(DateTime when) {
    _onScreenTimer?.cancel();
    final delay = when.difference(DateTime.now());
    if (delay.isNegative) return;
    _onScreenTimer = Timer(delay, () {
      // An event stays a notification even with the app open.
      if (_isOnScreen && scheduledKind != FakeEventType.event) {
        _takeOverScheduledCall(answered: false);
      }
    });
  }

  /// After an app restart, re-arm the timer for a call that is still pending.
  void _restoreOnScreenTimer() {
    final due = HiveService.scheduledCallAt;
    if (due != null) _startOnScreenTimer(due);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sendPendingDeclines();
      AlertDispatchTracker.instance.checkPending();
      LiveLocationService.instance.syncFromServer();
      _showIfDue();
    }
  }

  /// Runs when the app comes to the foreground. Shows a due call / alarm that
  /// is still ringing (e.g. the user opened the app instead of tapping the
  /// notification); an event that is still showing waits for its tap. One
  /// that was declined, dismissed or missed is cleared and declined on the
  /// server. "Decline" on the notification is handled
  /// outside the app ([onFakeCallBackgroundResponse]), which can't record
  /// it, so this is where it is made sure of.
  Future<void> _showIfDue() async {
    final due = HiveService.scheduledCallAt;
    if (due == null) return;

    final late = DateTime.now().difference(due);
    if (late.isNegative) return;
    // An event's notification is removed as soon as it is tapped, which
    // may be before the tap reaches the app: it is only treated as missed
    // after the whole answer window. A swipe is declined right away by
    // [onFakeCallBackgroundResponse].
    if (scheduledKind == FakeEventType.event && late < _missedAfter) return;
    if (late < _missedAfter &&
        (late < _justDue || await _notifications.isRinging())) {
      await _takeOverScheduledCall(answered: false);
      return;
    }

    final id = HiveService.scheduledCallId;
    await _setScheduled(null, null);
    _goHome();
    if (id != null) await declineCall(id);
  }

  /// Back to Home (the first screen) after a call was declined from the
  /// notification (Decline or swiped away), e.g. from Settings.
  void _goHome() {
    if (_callInProgress) return;
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  // --- Notification actions -------------------------------------------------

  void _onNotificationResponse(NotificationResponse response) {
    // A push shown while the app was open (plan notice, admin message…).
    if (FakeCallNotifications.isPushPayload(response.payload)) {
      PushService.instance.openFromNotificationPayload(response.payload!);
      return;
    }
    if (response.id == FakeCallNotifications.eventNowId) {
      unawaited(_onEventNowResponse(response));
      return;
    }
    // "Decline", or swiped away: decline and go back to Home. (A swipe is
    // normally reported to the background handler; this covers the rest.)
    if (FakeCallNotifications.isDecline(response)) {
      final id =
          HiveService.scheduledCallId ??
          FakeCallNotifications.parsePayload(response.payload).$2;
      cancel();
      _goHome();
      if (id != null) declineCall(id);
      return;
    }
    // Answer (call) or Snooze / Dismiss (alarm) skip the ringing screen;
    // a tap (or the full-screen intent) opens it. Tapping an event goes
    // straight to capture.
    _takeOverScheduledCall(
      answered: FakeCallNotifications.isAnswer(response),
      payload: response.payload,
    );
  }

  /// The "Notify Now" event reminder: tapped = capture, swiped = decline;
  /// on a locked phone, the reminder screen first.
  Future<void> _onEventNowResponse(NotificationResponse response) async {
    final id = FakeCallNotifications.parsePayload(response.payload).$2;
    final label =
        FakeEventNames.decode(HiveService.eventNowLabel) ??
        FakeEventNames.labelFor(FakeEventType.event, callerName: '');
    await HiveService.setEventNowLabel(null);
    await _notifications.cancelEventNow();
    await DeviceSettings.hideEventBanner();
    if (FakeCallNotifications.isDecline(response)) {
      _goHome();
      if (id != null) await declineCall(id);
      return;
    }
    await _runCall(
      kind: FakeEventType.event,
      answered: !await DeviceSettings.isDeviceLocked(),
      fakeCallId: id,
      label: label,
    );
  }

  /// The app takes over a scheduled call / alarm / event from the
  /// notification: clear it, stop the notification ringing, then run it
  /// in-app. A call scheduled by a push while the app was closed is not
  /// stored on the phone; its id and kind come from the notification's
  /// [payload] instead.
  Future<void> _takeOverScheduledCall({
    required bool answered,
    String? payload,
  }) async {
    if (_callInProgress) return;
    _onScreenTimer?.cancel();
    final stored = HiveService.scheduledCallId != null;
    final (payloadKind, payloadId) = FakeCallNotifications.parsePayload(
      payload,
    );
    // The same call can reach the app twice (the full-screen launch and the
    // notification, or the in-app timer): it rings once.
    if (!stored && payloadId != null && _ranCallIds.contains(payloadId)) {
      return;
    }
    final fakeCallId = stored ? HiveService.scheduledCallId : payloadId;
    final kind = stored ? scheduledKind : payloadKind;
    final label = _scheduledLabel(kind);
    if (fakeCallId != null) {
      _ranCallIds.add(fakeCallId);
      await HiveService.rememberFakeCall(fakeCallId);
    }
    await _setScheduled(null, null);
    await _notifications.cancel();
    await _runCall(
      kind: kind,
      // A tapped event goes straight to capture. On a locked phone its
      // full-screen intent opened the app: the reminder screen first.
      answered:
          answered ||
          (kind == FakeEventType.event &&
              !await DeviceSettings.isDeviceLocked()),
      fakeCallId: fakeCallId,
      label: label,
    );
  }

  /// Shows the ringing call, alarm or event screen (unless already
  /// [answered]), then the capture screen once it is answered.
  /// [fakeCallId] is null only for a call scheduled before calls went
  /// through the API. [label]: the alarm's label / the event's texts.
  ///
  /// Declined: the app goes to the background (Android), so Ringaroos is
  /// not left on screen.
  Future<void> _runCall({
    required FakeEventType kind,
    required bool answered,
    required FakeEventPreset label,
    int? fakeCallId,
  }) async {
    if (_callInProgress) return;
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    _callInProgress = true;
    var isAnswered = answered;
    if (!isAnswered) {
      isAnswered =
          await navigator.push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => switch (kind) {
                FakeEventType.alarm => FakeAlarmScreen(
                  fakeCallId: fakeCallId,
                  label: label.body,
                ),
                FakeEventType.event => FakeAlarmScreen.event(
                  fakeCallId: fakeCallId,
                  title: label.title,
                  detail: label.body,
                ),
                FakeEventType.call => IncomingCallScreen(
                  fakeCallId: fakeCallId,
                ),
              },
            ),
          ) ??
          false;
    }
    if (isAnswered && navigator.mounted) {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => CaptureScreen(fakeCallId: fakeCallId),
        ),
      );
    }
    _callInProgress = false;

    // The call (and capture) is over: locking the phone must hide the app
    // again. Turned on natively when the notification opened the app.
    await DeviceSettings.setShowOverLockScreen(false);

    // Declined: out of sight. (Answered: the capture screen does this once
    // the alert is sent, or when the call is rejected mid-capture.)
    if (!isAnswered) await DeviceSettings.moveToBackground();
  }
}
