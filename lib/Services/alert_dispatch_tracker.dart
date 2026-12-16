import 'dart:async';

import 'package:flutter/material.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/alert_model.dart';
import '../Presentation/Widgets/app_bottom_sheet.dart';
import '../Utils/hive_service.dart';
import '../Presentation/Call/capture_screen.dart';
import 'device_settings.dart';
import 'fake_call_coordinator.dart';

/// Follows the alerts sent with `async=1` (`POST /fake-calls/{id}/answered`
/// answers 202 with `alert_id` at once and messages the contacts
/// afterwards).
///
/// Each alert's id is saved on the phone until its result is shown, so
/// several alerts can be sending at once (a new call is never blocked) and a
/// result is still shown after the app was closed. While the app is open it
/// checks `GET /alerts/{id}` every [_pollEvery] for [_watchFor] after
/// sending; after that it checks again whenever the app opens or comes back.
///
/// The result names the contacts reached and lists any that were not
/// (`dispatch_log`). No plan or contact checks are needed here: a call
/// can't start without active contacts on the user's plan, so a failure
/// just says the alert could not be sent.
class AlertDispatchTracker {
  AlertDispatchTracker._();

  static final AlertDispatchTracker instance = AlertDispatchTracker._();

  static const Duration _pollEvery = Duration(seconds: 2);
  static const Duration _watchFor = Duration(seconds: 30);

  /// A pending alert older than this is dropped: the server finishes long
  /// before, so it can no longer be told apart from a lost one.
  static const Duration _forgetAfter = Duration(days: 1);

  /// How many alerts are still being sent; Home shows "Sending alert…".
  final ValueNotifier<int> sendingCount = ValueNotifier(0);

  /// Alerts being checked right now (so one is never checked twice at once).
  final Set<int> _watching = {};

  /// Alerts sent in this session, which get "still being sent" once
  /// [_watchFor] has passed.
  final Set<int> _sentThisSession = {};

  /// After `202`: saves [alertId] and checks it until it has a result.
  Future<void> track(int alertId) async {
    await HiveService.addPendingAlert(alertId, DateTime.now());
    _sentThisSession.add(alertId);
    _refreshCount();
    unawaited(_watch(alertId));
  }

  /// App start / back on screen: checks every alert still pending.
  void checkPending() {
    _refreshCount();
    if (HiveService.accessToken.isEmpty) return;
    for (final id in HiveService.pendingAlerts.keys) {
      unawaited(_watch(id));
    }
  }

  /// An `alert_result` push (or a tap on one): check that alert now instead
  /// of waiting for the next poll. Its result is shown only while it is
  /// still pending on the phone and then forgotten, so a push that arrives
  /// after the app already showed the result shows nothing again.
  void onPushResult(int alertId) {
    if (HiveService.accessToken.isEmpty) return;
    if (!HiveService.pendingAlerts.containsKey(alertId)) return;
    unawaited(_watch(alertId));
  }

  void _refreshCount() {
    sendingCount.value = HiveService.pendingAlerts.length;
  }

  /// Checks the alert every [_pollEvery] until [_watchFor] after it was sent
  /// (just once when that has passed), and shows the result when there is
  /// one.
  Future<void> _watch(int id) async {
    final sentAt = HiveService.pendingAlerts[id];
    if (sentAt == null || !_watching.add(id)) return;

    try {
      if (DateTime.now().difference(sentAt) > _forgetAfter) {
        await _forget(id);
        return;
      }
      final checkUntil = sentAt.add(_watchFor);
      while (true) {
        final response = await ApiFun.get(ApiConstants.alert(id), quiet: true);
        // Signed out (401), or the alert is gone (404): stop following it.
        if (response.statusCode == 401) return;
        if (response.statusCode == 404) {
          await _forget(id);
          return;
        }

        final data = response.data;
        final alert = response.isSuccess && data is Map<String, dynamic>
            ? AlertModel.fromJson(data)
            : null;
        if (alert != null && alert.dispatchStatus != null && !alert.isSending) {
          final justSent = _sentThisSession.contains(id);
          await _forget(id);
          await _showResult(alert, justSent: justSent);
          return;
        }

        // Still sending, or the check failed (no network, server error).
        if (!DateTime.now().isBefore(checkUntil)) {
          if (_sentThisSession.remove(id)) await _showStillSending();
          return;
        }
        await Future<void>.delayed(_pollEvery);
      }
    } finally {
      _watching.remove(id);
    }
  }

  Future<void> _forget(int id) async {
    _sentThisSession.remove(id);
    await HiveService.removePendingAlert(id);
    _refreshCount();
  }

  // --- Messages -------------------------------------------------------------

  /// `sent` / `partial`: who was alerted, plus who was not. `failed`: could
  /// not be sent, plus the reasons the log gives.
  ///
  /// "Message Sent" closes by itself after
  /// [CaptureScreen.messageSentShownFor]. [justSent]: the alert was sent
  /// from this phone a moment ago (not a result shown when the app is opened
  /// later); then the app also goes to the background.
  Future<void> _showResult(AlertModel alert, {bool justSent = false}) {
    final reached = alert.reachedContacts;
    final missed = _missedText(alert.missed);
    final monthlyLimit =
        alert.dispatchCode == ApiErrorCodes.monthlyLimitReached;

    if (monthlyLimit && (alert.isFailed || reached.isEmpty)) {
      return _showMessage(
        title: 'Monthly Limit Reached',
        message:
            'Your emergency alert could not be sent. '
            '${ApiResponse.monthlyLimitText()}$missed',
      );
    }
    if (alert.isFailed || reached.isEmpty) {
      return _showMessage(
        title: 'Could Not Send',
        message:
            'Your emergency alert could not be sent. Please try again.'
            '$missed',
      );
    }
    // Right after the call it closes by itself (no OK needed) and the app
    // goes out of sight (Android only; iOS stays on Home).
    return _showMessage(
      title: 'Message Sent',
      message:
          'Your emergency alert was sent to ${_names(reached)}.$missed'
          '${monthlyLimit ? '\n\n${ApiResponse.monthlyLimitText()}' : ''}',
      onOk: justSent ? DeviceSettings.moveToBackground : null,
      autoCloseAfter: CaptureScreen.messageSentShownFor,
    );
  }

  /// "\n\nNot sent:\n• Imdadul 2 (SMS): this contact's phone number has not
  /// been confirmed yet." ([reasonFor]).
  static String _missedText(List<AlertDispatchEntry> missed) {
    if (missed.isEmpty) return '';
    final lines = missed.map((entry) {
      final reason = reasonFor(entry.detail);
      final who = '${entry.contact} (${entry.channelLabel})';
      return '• ${reason.isEmpty ? who : '$who: $reason'}';
    });
    return '\n\nNot sent:\n${lines.join('\n')}';
  }

  /// Why a contact was not reached, in words for the user. The server's own
  /// reasons ("Not sent: this contact's phone number has not been confirmed
  /// yet.") are kept without "Not sent:"; a provider's technical error
  /// ("Meta WhatsApp error: API access blocked.", "Twilio error: …") is not
  /// shown — it stays in the admin's alert log.
  static String reasonFor(String? detail) {
    final text = (detail ?? '').trim();
    final notSent = RegExp(r'^Not sent:\s*', caseSensitive: false);
    if (notSent.hasMatch(text)) return text.replaceFirst(notSent, '').trim();
    return 'the message could not be delivered right now.';
  }

  /// "Ann", "Ann and Bob", "Ann, Bob and Cat".
  static String _names(List<String> names) {
    if (names.length == 1) return names.first;
    return '${names.sublist(0, names.length - 1).join(', ')} and '
        '${names.last}';
  }

  Future<void> _showStillSending() {
    return _showMessage(
      title: 'Sending Alert',
      message:
          'Your emergency alert is still being sent. We will show you the '
          'result when you next open the app.',
    );
  }

  Future<void> _showMessage({
    required String title,
    required String message,
    VoidCallback? onOk,
    Duration? autoCloseAfter,
  }) async {
    final context = await _screenContext();
    if (context == null || !context.mounted) return;
    final navigator = Navigator.of(context);
    await AppBottomSheet.show(
      context: context,
      title: title,
      subtitle: message,
      primaryButtonText: 'OK',
      isDarkMode: HiveService.userProfile?.isDarkTheme ?? false,
      autoCloseAfter: autoCloseAfter,
      onPrimaryPressed: () {
        navigator.pop();
        onOk?.call();
      },
    );
  }

  /// Where to show a message: waits until no fake call is on screen, so a
  /// result never covers the next call.
  static Future<BuildContext?> _screenContext() async {
    while (FakeCallCoordinator.instance.isCallInProgress) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    return FakeCallCoordinator.navigatorKey.currentContext;
  }
}
