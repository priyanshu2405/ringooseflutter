import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../Data/models/fake_event_type.dart';
import '../Themes/app_color.dart';
import '../Utils/hive_service.dart';
import 'device_settings.dart';
import 'fake_event_names.dart';
import 'fake_call_service.dart';
import 'ringtone_service.dart';

/// Called for notification actions handled without opening the app
/// ("Decline"; on Android always, on iOS when the app isn't running) and when
/// a fake call / alarm / event notification is swiped away (both mean
/// decline; works even when the app is closed). Runs in a separate isolate:
/// reads the call id (from the payload, else the scheduled call) and token,
/// then tells the server.
/// Nothing is written here — the app may have the same Hive box open — so
/// the app clears the call and re-sends the decline on its next start or
/// resume ([FakeCallCoordinator]), which also covers a failed request.
@pragma('vm:entry-point')
Future<void> onFakeCallBackgroundResponse(NotificationResponse response) async {
  if (!FakeCallNotifications.isDecline(response)) return;
  try {
    DartPluginRegistrant.ensureInitialized();
    await HiveService.init();
    final id =
        FakeCallNotifications.parsePayload(response.payload).$2 ??
        (response.id == FakeCallNotifications.callId
            ? HiveService.scheduledCallId
            : null);
    final token = HiveService.accessToken;
    await HiveService.close();
    if (id != null && token.isNotEmpty) {
      await FakeCallService.declineInBackground(id, token);
    }
  } catch (e) {
    debugPrint('FakeCallNotifications: background decline failed: $e');
  }
}

/// Wraps flutter_local_notifications for the fake call, alarm and event:
/// - call: a ringing, call-style notification with Answer / Decline;
/// - alarm: the same ringing, full-screen notification with Snooze /
///   Dismiss (both answer it);
/// - event: a normal reminder with the phone's notification sound; tapping
///   it answers it.
/// Swiping any of them away declines it.
///
/// The call is scheduled with the OS ([schedule]). On Android the plugin uses
/// `AlarmManager.setAlarmClock` and posts the notification from a native
/// receiver at that time — no Flutter code has to start first, so Doze on a
/// locked phone can't delay it.
class FakeCallNotifications {
  FakeCallNotifications._();

  static final FakeCallNotifications instance = FakeCallNotifications._();

  /// The scheduled call / alarm / event (one at a time).
  static const int callId = 1001;

  /// An event started with "Notify Now"; kept apart from [callId] so it
  /// never touches a scheduled call.
  static const int eventNowId = 1002;

  static const String actionAnswer = 'answer';
  static const String actionDecline = 'decline';
  static const String actionSnooze = 'snooze';
  static const String actionStopAlarm = 'stop_alarm';

  static const String _iosCallCategory = 'fake_call';
  static const String _iosAlarmCategory = 'fake_alarm';
  static const String _iosEventCategory = 'fake_event';

  /// The default alarm label and event texts. The user can choose others
  /// in Settings → Alarm & Event Names ([FakeEventNames]).
  static const String alarmLabel = FakeEventNames.defaultAlarmLabel;

  /// "Decline" was tapped, or the notification was swiped away.
  static bool isDecline(NotificationResponse response) =>
      response.actionId == actionDecline ||
      response.notificationResponseType ==
          NotificationResponseType.notificationDismissed;

  /// "Answer" on a call, or Snooze / Dismiss on an alarm: straight to the
  /// capture step.
  static bool isAnswer(NotificationResponse response) =>
      response.actionId == actionAnswer ||
      response.actionId == actionSnooze ||
      response.actionId == actionStopAlarm;

  /// `<kind>:<fake call id>`, e.g. `alarm:112`.
  static String payloadFor(FakeEventType kind, int? fakeCallId) =>
      '${kind.apiValue}:${fakeCallId ?? ''}';

  static String _payload(FakeEventType kind, int? fakeCallId) =>
      payloadFor(kind, fakeCallId);

  /// The kind and server id a notification was posted for. Notifications
  /// from older versions (payload `fake_call`) are a call with no id here.
  static (FakeEventType, int?) parsePayload(String? payload) {
    final parts = (payload ?? '').split(':');
    if (parts.length != 2) return (FakeEventType.call, null);
    return (FakeEventType.fromApi(parts[0]), int.tryParse(parts[1]));
  }

  // Bump the suffix whenever the channel's sound/importance change: Android
  // ignores edits to an existing channel, so a new id forces a fresh one.
  // v5: on the alarm volume, so it rings like an alarm clock even when the
  // phone is on silent or vibrate (v4 used the ringtone volume).
  static const String _channelId = 'fake_call_channel_v5';

  /// Channels of older versions, removed at start-up.
  static const List<String> _oldChannelIds = [
    'fake_call_channel_v4',
    'fake_event_channel_v1',
  ];
  static const String _channelName = 'Fake Call';

  /// Normal importance-high channel with the phone's default notification
  /// sound, for the fake event.
  // v2: on the alarm volume (v1 used the notification volume).
  static const String _eventChannelId = 'fake_event_channel_v2';
  static const String _eventChannelName = 'Fake Event';

  /// The event when the app shows its own reminder box (Android, "Display
  /// over other apps" allowed): the notification only waits in the
  /// notification shade, without a pop-up or sound, so the reminder is not
  /// shown twice.
  static const String _eventQuietChannelId = 'fake_event_quiet_v1';
  static const String _eventQuietChannelName = 'Fake Event (in shade)';

  /// Plan notices, alert results and admin messages. The server's pushes
  /// name the same channel (`FcmPushGateway::ANDROID_CHANNEL`), so they
  /// look the same whether the app was open or closed.
  static const String updatesChannelId = 'ringaroos_updates';
  static const String _updatesChannelName = 'Updates';

  /// Notifications the app posts for a push that arrived while it was open
  /// carry `push:<json data>` as their payload (see [showUpdate]).
  static const String pushPayloadPrefix = 'push:';

  static bool isPushPayload(String? payload) =>
      payload != null && payload.startsWith(pushPayloadPrefix);

  /// The device ringtone, resolved natively in [init]. The settings alias
  /// (content://settings/system/ringtone) is silent as a notification sound on
  /// Android 10, so we use the actual resolved URI.
  AndroidNotificationSound? _ringtone;

  /// Android FLAG_INSISTENT: repeats the ringtone until the user acts.
  static const int _flagInsistent = 4;

  /// Like a real call, stop ringing after a minute if nobody answers.
  static const int _ringTimeoutMs = 60000;

  /// The event reminder stays on screen until it is tapped or swiped away,
  /// for at most this long (the same as the app's answer window,
  /// [FakeCallCoordinator]'s `_missedAfter`).
  static const int eventTimeoutMs = 120000;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Set once the plugin is initialized in this isolate. On iOS a push can be
  /// handled in the app's own isolate; initializing again there would drop
  /// the app's tap handler.
  bool _initialized = false;

  /// Sets up the time zone, the plugin with the tap/action handler, and the
  /// Android channels (ringing, event, updates).
  Future<void> init({
    required void Function(NotificationResponse response) onResponse,
  }) async {
    await _setTimezone();

    // Resolve the real ringtone URI while MainActivity is available.
    final uri = await DeviceSettings.defaultRingtoneUri();
    if (uri != null) _ringtone = UriAndroidNotificationSound(uri);

    await _initPlugin(onResponse: onResponse);
    _initialized = true;
    await _createAndroidChannel();
    await _createEventChannel();
    await _deleteOldChannels();
    await _createEventQuietChannel();
    await _createUpdatesChannel();
  }

  /// For a push handled outside the app ([onPushBackgroundMessage]): enough
  /// to schedule a call. The channels already exist (the app created them),
  /// and taps still reach the app, which registers its own handler.
  Future<void> initForBackground() async {
    if (_initialized) return;
    await _setTimezone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveBackgroundNotificationResponse: onFakeCallBackgroundResponse,
    );
    _initialized = true;
  }

  Future<void> _setTimezone() async {
    tz_data.initializeTimeZones();
    // Without this, tz.local stays UTC and the call is scheduled for the
    // wrong wall-clock time (off by the device's UTC offset).
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('FakeCallNotifications: could not set local timezone: $e');
    }
  }

  Future<void> _initPlugin({
    required void Function(NotificationResponse response) onResponse,
  }) async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    final iosInit = DarwinInitializationSettings(
      // Permissions are requested from Home, after our own explanation dialog.
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          _iosCallCategory,
          actions: [
            DarwinNotificationAction.plain(
              actionAnswer,
              'Answer',
              options: {DarwinNotificationActionOption.foreground},
            ),
            DarwinNotificationAction.plain(
              actionDecline,
              'Decline',
              options: {DarwinNotificationActionOption.destructive},
            ),
          ],
          options: {
            DarwinNotificationCategoryOption.hiddenPreviewShowTitle,
            // Tells the app when the notification is swiped away (decline).
            DarwinNotificationCategoryOption.customDismissAction,
          },
        ),
        DarwinNotificationCategory(
          _iosAlarmCategory,
          actions: [
            DarwinNotificationAction.plain(
              actionSnooze,
              'Snooze',
              options: {DarwinNotificationActionOption.foreground},
            ),
            DarwinNotificationAction.plain(
              actionStopAlarm,
              'Dismiss',
              options: {DarwinNotificationActionOption.foreground},
            ),
          ],
          options: {
            DarwinNotificationCategoryOption.hiddenPreviewShowTitle,
            DarwinNotificationCategoryOption.customDismissAction,
          },
        ),
        DarwinNotificationCategory(
          _iosEventCategory,
          options: {
            DarwinNotificationCategoryOption.hiddenPreviewShowTitle,
            DarwinNotificationCategoryOption.customDismissAction,
          },
        ),
      ],
    );

    await _plugin.initialize(
      settings: InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: onFakeCallBackgroundResponse,
    );
  }

  /// Creates the high-importance ringing channel. Full-screen intents are
  /// ignored on channels below high importance, and a channel's sound can't
  /// change after creation (see [_channelId]).
  Future<void> _createAndroidChannel() async {
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Rings when a scheduled fake call is due',
        importance: Importance.max,
        playSound: true,
        sound: _ringtone,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
      ),
    );
  }

  /// The fake event's channel: a reminder with the phone's default
  /// notification sound, on the alarm volume (heard on silent too).
  Future<void> _createEventChannel() async {
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _eventChannelId,
        _eventChannelName,
        description: 'Shows the reminder for a fake event',
        importance: Importance.high,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
      ),
    );
  }

  /// Removes the channels of older versions ([_oldChannelIds] and their
  /// ringtone channels), so Settings → Notifications lists only current ones.
  Future<void> _deleteOldChannels() async {
    final android = _android;
    if (android == null) return;
    try {
      final channels = await android.getNotificationChannels() ?? const [];
      for (final channel in channels) {
        final old = _oldChannelIds.any(
          (id) => channel.id == id || channel.id.startsWith('${id}_'),
        );
        if (old) await android.deleteNotificationChannel(channelId: channel.id);
      }
    } catch (e) {
      debugPrint('FakeCallNotifications: removing old channels failed: $e');
    }
  }

  Future<void> _createEventQuietChannel() async {
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _eventQuietChannelId,
        _eventQuietChannelName,
        description:
            'The fake event while Ringaroos shows its own reminder on screen',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
      ),
    );
  }

  Future<void> _createUpdatesChannel() async {
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        updatesChannelId,
        _updatesChannelName,
        description: 'Plan notices, alert results and messages from Ringaroos',
        importance: Importance.high,
      ),
    );
  }

  /// Shows a push that arrived while the app was open (Android does not show
  /// it by itself then, and iOS is told not to). [id] keeps one notification
  /// per subject, like the push's own collapse key. [payload] comes back to
  /// the app's tap handler.
  Future<void> showUpdate({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          updatesChannelId,
          _updatesChannelName,
          channelDescription:
              'Plan notices, alert results and messages from Ringaroos',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
      ),
      payload: '$pushPayloadPrefix$payload',
    );
  }

  /// The channel (and sound) for the ringtone chosen in Settings → Choose
  /// Ringtone. A channel's sound is fixed once created, so each bundled
  /// ringtone gets its own channel (`<_channelId>_<id>`, sound
  /// `res/raw/ringtone_<id>`); channels of previously chosen ringtones are
  /// removed. The sound is referenced by file name, so new files from the
  /// client with the same names work without a new channel.
  Future<(String, AndroidNotificationSound?)> _ringtoneChannel() async {
    final ringtone = RingtoneService.selected;
    final android = _android;
    if (ringtone == null || android == null) {
      await _deleteRingtoneChannels(keep: null);
      return (_channelId, _ringtone);
    }

    final channelId = '${_channelId}_${ringtone.id}';
    final sound = RawResourceAndroidNotificationSound(ringtone.soundName);
    try {
      await android.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          _channelName,
          description: 'Rings when a scheduled fake call is due',
          importance: Importance.max,
          playSound: true,
          sound: sound,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
        ),
      );
      await _deleteRingtoneChannels(keep: channelId);
      return (channelId, sound);
    } catch (e) {
      debugPrint('FakeCallNotifications: ringtone channel failed: $e');
      return (_channelId, _ringtone);
    }
  }

  /// Removes channels made for earlier ringtone choices (except [keep]).
  Future<void> _deleteRingtoneChannels({required String? keep}) async {
    final android = _android;
    if (android == null) return;
    try {
      final channels = await android.getNotificationChannels() ?? const [];
      for (final channel in channels) {
        if (channel.id.startsWith('${_channelId}_') && channel.id != keep) {
          await android.deleteNotificationChannel(channelId: channel.id);
        }
      }
    } catch (e) {
      debugPrint('FakeCallNotifications: cleaning channels failed: $e');
    }
  }

  /// Returns the response if the app was launched by tapping a fake call /
  /// alarm / event notification (or one of its actions), otherwise null.
  Future<NotificationResponse?> appLaunchResponse() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      return details!.notificationResponse;
    }
    return null;
  }

  /// Asks for notification permission (Android 13+ / iOS). Returns whether it
  /// was granted.
  Future<bool> requestNotificationPermission() async {
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    return false;
  }

  /// Android 13+: whether notifications are allowed.
  Future<bool> areNotificationsEnabled() async {
    final android = _android;
    if (android == null) return true; // iOS handled via its own request.
    return await android.areNotificationsEnabled() ?? false;
  }

  /// Android 12+: whether the app may schedule exact alarms (needed so the
  /// call rings at the precise minute). Always true on older versions / iOS.
  Future<bool> canScheduleExactAlarms() async {
    final android = _android;
    if (android == null) return true;
    return await android.canScheduleExactNotifications() ?? true;
  }

  /// Opens the system page where the user grants the exact-alarm permission.
  Future<void> requestExactAlarmsPermission() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// Whether the scheduled call / alarm / event notification is currently
  /// showing. False once the user declined it, swiped it away or it timed
  /// out unanswered.
  Future<bool> isRinging() async {
    try {
      final active = await _plugin.getActiveNotifications();
      return active.any((n) => n.id == callId);
    } catch (e) {
      debugPrint('FakeCallNotifications: getActiveNotifications failed: $e');
      return false;
    }
  }

  /// Schedules the [kind]'s notification for [when] with the OS.
  ///
  /// Android: `alarmClock` mode uses `AlarmManager.setAlarmClock`, which is
  /// exempt from Doze, and the notification is posted by a native receiver —
  /// so it goes off on time even on a locked, idle phone or after the app
  /// was killed. iOS: a time-sensitive notification (call and alarm).
  ///
  /// [label] is the title and text: "Incoming call" and the caller's name,
  /// "Alarm" and its label, or the event's title and line
  /// ([FakeEventNames.labelFor]).
  Future<void> schedule({
    required DateTime when,
    required FakeEventType kind,
    required int? fakeCallId,
    required FakeEventPreset label,
    bool quietEvent = false,
  }) async {
    final details = kind == FakeEventType.event
        ? (quietEvent ? _eventQuietDetails() : _eventDetails())
        : await _ringingDetails(kind);
    await _plugin.zonedSchedule(
      id: callId,
      title: label.title,
      body: label.body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      payload: _payload(kind, fakeCallId),
    );
  }

  /// "Notify Now": shows the event reminder at once. [quiet]: the app shows
  /// its own reminder box, so the notification only waits in the shade.
  Future<void> showEventNow({
    required int fakeCallId,
    required FakeEventPreset label,
    bool quiet = false,
  }) async {
    await _plugin.show(
      id: eventNowId,
      title: label.title,
      body: label.body,
      notificationDetails: quiet ? _eventQuietDetails() : _eventDetails(),
      payload: _payload(FakeEventType.event, fakeCallId),
    );
  }

  /// The call / alarm: rings with the chosen ringtone, full screen over the
  /// lock screen.
  Future<NotificationDetails> _ringingDetails(FakeEventType kind) async {
    final isAlarm = kind == FakeEventType.alarm;
    final (channelId, sound) = await _ringtoneChannel();
    // iOS plays `<soundName>.caf` from the app bundle (max 30 s, no loop);
    // if the file is missing it falls back to the default sound.
    final iosSound = RingtoneService.selected?.soundName;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        _channelName,
        channelDescription: 'Rings when a scheduled fake call is due',
        importance: Importance.max,
        priority: Priority.max,
        category: isAlarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.call,
        // Shows the call / alarm screen over the lock screen when the phone
        // is locked/asleep; a ringing heads-up banner when it is in use.
        fullScreenIntent: true,
        // Can be swiped away; a swipe declines it (reported to
        // [onFakeCallBackgroundResponse], even when the app is closed).
        ongoing: false,
        dismissIsolate: NotificationDismissedIsolate.background,
        autoCancel: false,
        playSound: true,
        sound: sound,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        additionalFlags: Int32List.fromList(const [_flagInsistent]),
        timeoutAfter: _ringTimeoutMs,
        visibility: NotificationVisibility.public,
        actions: isAlarm
            ? const [
                // Both lead to the capture step, like answering a call.
                AndroidNotificationAction(
                  actionSnooze,
                  'Snooze',
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  actionStopAlarm,
                  'Dismiss',
                  titleColor: AppColor.primary,
                  showsUserInterface: true,
                ),
              ]
            : const [
                // Brand red. Android only colours action text on some
                // versions; where it doesn't, the default colour is used.
                AndroidNotificationAction(
                  actionAnswer,
                  'Answer',
                  titleColor: AppColor.primary,
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(actionDecline, 'Decline'),
              ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        sound: iosSound == null ? null : '$iosSound.caf',
        presentBanner: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
        categoryIdentifier: isAlarm ? _iosAlarmCategory : _iosCallCategory,
        dismissIsolate: NotificationDismissedIsolate.background,
      ),
    );
  }

  /// The event: a reminder with the phone's notification sound that stays
  /// on screen until it is tapped or swiped away (at most
  /// [eventTimeoutMs]).
  ///
  /// Android only keeps a banner on screen when it has a full-screen
  /// intent: while the phone is in use it stays at the top instead of
  /// sliding away after a few seconds; on a locked phone the app opens its
  /// own reminder screen over the lock screen (see [FakeCallCoordinator]).
  /// iOS decides how long a banner stays (Settings → Notifications →
  /// Ringaroos → Banner Style: Persistent); time-sensitive lets it through
  /// Focus modes.
  /// The event while the app shows its own reminder box ([quietEvent]):
  /// in the shade only, no pop-up or sound; tapping or swiping it works as
  /// usual. Removed after the same time.
  NotificationDetails _eventQuietDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _eventQuietChannelId,
        _eventQuietChannelName,
        channelDescription:
            'The fake event while Ringaroos shows its own reminder on screen',
        importance: Importance.low,
        priority: Priority.low,
        category: AndroidNotificationCategory.reminder,
        playSound: false,
        enableVibration: false,
        autoCancel: true,
        timeoutAfter: eventTimeoutMs,
        dismissIsolate: NotificationDismissedIsolate.background,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  NotificationDetails _eventDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _eventChannelId,
        _eventChannelName,
        channelDescription: 'Shows the reminder for a fake event',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        fullScreenIntent: true,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        autoCancel: true,
        timeoutAfter: eventTimeoutMs,
        // A swipe declines it, like the call.
        dismissIsolate: NotificationDismissedIsolate.background,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
        categoryIdentifier: _iosEventCategory,
        dismissIsolate: NotificationDismissedIsolate.background,
      ),
    );
  }

  /// Removes the scheduled call / alarm / event (or stops it ringing).
  Future<void> cancel() async {
    await _plugin.cancel(id: callId);
  }

  /// Removes the "Notify Now" event reminder.
  Future<void> cancelEventNow() async {
    await _plugin.cancel(id: eventNowId);
  }
}
