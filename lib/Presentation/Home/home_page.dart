import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Data/core/api_functions.dart';
import 'package:app_flutter_ringaroos/Data/models/user_model.dart';
import 'package:app_flutter_ringaroos/Services/alert_dispatch_tracker.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/contact_notice_sheet.dart';
import 'package:app_flutter_ringaroos/Services/call_permission_flow.dart';
import 'package:app_flutter_ringaroos/Services/device_settings.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_coordinator.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_service.dart';
import 'package:app_flutter_ringaroos/Services/live_location_service.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/upgrade_required_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Add contacts/add_contacts_list_screen.dart';
import 'package:app_flutter_ringaroos/Services/user_service.dart';
import 'package:app_flutter_ringaroos/Services/push_service.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:app_flutter_ringaroos/Utils/app_route_observer.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_outlined_button.dart';

import 'widgets/fake_event_type_toggle.dart';
import 'widgets/home_action_button.dart';
import 'widgets/home_header.dart';
import 'widgets/media_toggle.dart';
import 'widgets/timer_circle.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with RouteAware {
  // Start from the profile saved on the phone (so a restart keeps the last
  // choice), then refresh it from GET /me.
  late bool _isDarkMode = HiveService.userProfile?.isDarkTheme ?? false;
  late bool _isVideo = HiveService.captureVideo;

  /// Call / Alarm / Event switch: the `kind` saved with `PATCH /me` and
  /// read back from `GET /me`.
  late FakeEventType _eventType = FakeEventType.fromApi(
    HiveService.userProfile?.kind,
  );
  late bool _shareLiveLocation =
      HiveService.homeShareLiveLocation ??
      HiveService.userProfile?.shareLiveLocation ??
      false;
  late int _trackingMinutes = HiveService.trackingMinutes;
  bool _isUpdatingTracking = false;

  /// The timer works in minutes on Android and in seconds on iOS (1–60).
  static final bool _timerInSeconds = Platform.isIOS;
  int _selectedTimer = 5;
  bool _isSaving = false;

  Duration get _timerDelay => _timerInSeconds
      ? Duration(seconds: _selectedTimer)
      : Duration(minutes: _selectedTimer);

  /// e.g. "5 minutes" or "1 second".
  String get _timerLabel {
    final unit = _timerInSeconds ? 'second' : 'minute';
    return '$_selectedTimer $unit${_selectedTimer == 1 ? '' : 's'}';
  }

  /// GET /me is running (starts true: it runs as soon as Home opens).
  bool _isRefreshing = true;

  @override
  void initState() {
    super.initState();
    _refreshProfile();
    // Alert times are shown in the user's time zone; sent only when changed.
    UserService.syncTimezone();
    // Lets the server push to this phone (no-op until Firebase is set up).
    PushService.instance.syncToken();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  /// The user came back to Home from another screen.
  @override
  void didPopNext() => _refreshProfile();

  /// `GET /me` behind the loader; updates the theme and Photo/Video choice.
  Future<void> _refreshProfile() async {
    setState(() => _isRefreshing = true);
    final (user, _) = await UserService.fetchMe();
    if (!mounted) return;
    setState(() {
      _isRefreshing = false;
      if (user != null) {
        _isDarkMode = user.isDarkTheme;
        _isVideo = user.capturesVideo;
        _eventType = FakeEventType.fromApi(user.kind);
        _shareLiveLocation =
            HiveService.homeShareLiveLocation ?? user.shareLiveLocation;
      }
      _trackingMinutes = HiveService.trackingMinutes;
    });
    // Signed up before the emergency contacts notice existed: shown once.
    if (user != null && ModalRoute.of(context)?.isCurrent == true) {
      await ContactNoticeSheet.showOnceIfNeeded(
        context,
        user,
        isDarkMode: _isDarkMode,
      );
    }
  }

  /// e.g. "3:45 PM", or "3:45:20 PM" when the timer is in seconds.
  String _formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final second = _timerInSeconds
        ? ':${time.second.toString().padLeft(2, '0')}'
        : '';
    return '$hour:$minute$second ${time.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Asks first, then `POST /fake-calls/{id}/cancel`; the phone's own timer
  /// is stopped only once the server confirms.
  Future<void> _onCancelScheduledCall() async {
    final navigator = Navigator.of(context);
    final label = FakeCallCoordinator.instance.scheduledKind.label;
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Cancel Scheduled $label',
      subtitle:
          'Are you sure you want to cancel your scheduled fake '
          '${label.toLowerCase()}?',
      primaryButtonText: 'Cancel',
      secondaryButtonText: 'Keep It',
      isDarkMode: _isDarkMode,
      onPrimaryPressed: () => navigator.pop(true),
      onSecondaryPressed: () => navigator.pop(false),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    final response = await FakeCallCoordinator.instance.cancelScheduledCall();
    if (!mounted) return;
    setState(() => _isSaving = false);

    // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
    if (response.code == ApiErrorCodes.noInternet ||
        response.statusCode == 401) {
      return;
    }
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: response.isSuccess
          ? 'Your scheduled fake ${label.toLowerCase()} has been cancelled.'
          : response.statusCode >= 500
          ? 'Something went wrong!'
          // 409: the call is already over.
          : response.message,
      primaryButtonText: 'Ok',
      isDarkMode: _isDarkMode,
    );
  }

  Future<void> _onToggleHomeLiveLocation(bool value) async {
    final previous = _shareLiveLocation;
    setState(() => _shareLiveLocation = value);
    final user = await _save(UserService.updateShareLiveLocation(value));
    if (!mounted) return;
    if (user != null) {
      setState(() => _shareLiveLocation = user.shareLiveLocation);
      await HiveService.setHomeShareLiveLocation(user.shareLiveLocation);
    } else {
      setState(() => _shareLiveLocation = previous);
    }
  }

  Future<void> _onSelectTrackingMinutes(int minutes) async {
    setState(() => _trackingMinutes = minutes);
    await HiveService.setTrackingMinutes(minutes);
  }

  Future<void> _onStartSharing(int alertId) async {
    if (_isUpdatingTracking) return;
    setState(() => _isUpdatingTracking = true);
    final error = await LiveLocationService.instance.startForAlert(
      alertId,
      minutes: _trackingMinutes,
    );
    if (!mounted) return;
    setState(() => _isUpdatingTracking = false);
    if (error != null) {
      AppBottomSheet.show(
        context: context,
        title: 'Live Location',
        subtitle: error,
        primaryButtonText: 'Ok',
        isDarkMode: _isDarkMode,
      );
    }
  }

  Future<void> _onStopSharing() async {
    if (_isUpdatingTracking) return;
    setState(() => _isUpdatingTracking = true);
    final error = await LiveLocationService.instance.stop();
    if (!mounted) return;
    setState(() => _isUpdatingTracking = false);
    if (error != null && error.isNotEmpty) {
      AppBottomSheet.show(
        context: context,
        title: 'Live Location',
        subtitle: error,
        primaryButtonText: 'Ok',
        isDarkMode: _isDarkMode,
      );
    }
  }

  /// Call / Alarm / Event: shown at once, saved with `PATCH /me` (`kind`)
  /// so Home opens on it again. Put back if saving fails.
  Future<void> _onEventTypeChanged(FakeEventType type) async {
    final previous = _eventType;
    setState(() => _eventType = type);
    final user = await _save(UserService.updateKind(type));
    if (!mounted) return;
    setState(
      () => _eventType = user == null
          ? previous
          : FakeEventType.fromApi(user.kind ?? type.apiValue),
    );
  }

  // Theme and capture mode are saved with PATCH /me behind the loader and
  // change on screen once the server has saved them.
  Future<void> _toggleTheme() async {
    final user = await _save(UserService.updateTheme(isDarkMode: !_isDarkMode));
    if (user != null) setState(() => _isDarkMode = user.isDarkTheme);
  }

  Future<void> _onCaptureModeChanged(bool isVideo) async {
    // A scheduled call was created with the current mode; changing it now
    // would make the capture differ from the call the server recorded.
    final scheduledAt = FakeCallCoordinator.instance.scheduledCallAt.value;
    if (scheduledAt != null && scheduledAt.isAfter(DateTime.now())) {
      AppBottomSheet.show(
        context: context,
        title: 'Call Scheduled',
        subtitle:
            'You can\'t change Photo / Video while a fake call is scheduled. '
            'Cancel the scheduled call or wait for it to finish, then change '
            'it.',
        primaryButtonText: 'Ok',
        isDarkMode: _isDarkMode,
      );
      return;
    }

    final user = await _save(UserService.updateCaptureMode(isVideo: isVideo));
    if (user != null) setState(() => _isVideo = user.capturesVideo);
  }

  /// Runs a PATCH /me with the loader; shows the error and returns null if it
  /// fails.
  Future<UserModel?> _save(Future<(UserModel?, ApiResponse)> request) async {
    setState(() => _isSaving = true);
    final (user, response) = await request;
    if (!mounted) return null;
    setState(() => _isSaving = false);

    // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
    if (user == null &&
        response.code != ApiErrorCodes.noInternet &&
        response.statusCode != 401) {
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message,
        primaryButtonText: 'Ok',
        isDarkMode: _isDarkMode,
      );
    }
    return user;
  }

  /// Forces the user through any missing permissions before a call can start,
  /// then warns if device location is switched off ([_confirmLocationOn]).
  /// Returns false if a required permission wasn't granted, or the user
  /// left the location sheet without turning it on or continuing anyway.
  Future<bool> _ensurePermissions() async {
    if (!await CallPermissionFlow.allGranted()) {
      if (!mounted) return false;
      if (!await CallPermissionFlow.run(context, force: true)) return false;
    }
    return mounted && await _confirmLocationOn();
  }

  /// Location permission can be granted while the device's GPS is still off,
  /// in which case no location can be shared. Warns and offers to turn it
  /// on, but lets the user continue — the rest of the alert still works.
  ///
  /// Returns true once location is on or the user chose "Continue Anyway".
  /// "Turn On Location" opens the settings and waits for the user to come
  /// back: still off = the sheet again; nothing starts in the meantime.
  /// Closing the sheet another way cancels.
  Future<bool> _confirmLocationOn() async {
    while (!await Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return false;
      final navigator = Navigator.of(context);
      final turnOn = await AppBottomSheet.show<bool>(
        context: context,
        title: 'Location Is Off',
        subtitle:
            "Your phone's location (GPS) is turned off, so your location "
            "won't be shared with your emergency contacts. Turn it on for the "
            'full alert.',
        primaryButtonText: 'Turn On Location',
        secondaryButtonText: 'Continue Anyway',
        isDarkMode: _isDarkMode,
        onPrimaryPressed: () => navigator.pop(true),
        onSecondaryPressed: () => navigator.pop(false),
      );
      if (turnOn == false) return true; // Continue Anyway
      if (turnOn != true || !mounted) return false; // Sheet closed
      await _openSettingsAndWaitForReturn();
    }
    return mounted;
  }

  /// Opens the phone's location settings and completes once the user is
  /// back in the app.
  Future<void> _openSettingsAndWaitForReturn() async {
    final returned = Completer<void>();
    final listener = AppLifecycleListener(
      onResume: () {
        if (!returned.isCompleted) returned.complete();
      },
    );
    try {
      if (!await Geolocator.openLocationSettings()) return;
      await returned.future;
    } finally {
      listener.dispose();
    }
  }

  bool _ensureNotSharingLiveLocation() {
    if (LiveLocationService.instance.state.value?.active != true) {
      return true;
    }
    AppBottomSheet.show(
      context: context,
      title: 'Live Location Active',
      subtitle:
          'You are currently sharing your live location. Tap "Stop sharing" '
          'first before starting or scheduling a new fake call.',
      primaryButtonText: 'Ok',
      isDarkMode: _isDarkMode,
    );
    return false;
  }

  /// Call Now / Ring Now / Notify Now.
  Future<void> _onStartNowPressed() async {
    if (!_ensureNotSharingLiveLocation()) return;
    if (!await _ensurePermissions()) return;
    final kind = _eventType;
    final fakeCallId = await _createCall(kind: kind);
    if (fakeCallId == null) return;
    await FakeCallCoordinator.instance.startNow(
      kind: kind,
      fakeCallId: fakeCallId,
    );
  }

  /// `POST /fake-calls` behind the loader. Returns the new call's id, or null
  /// (after explaining why) when no call can start.
  Future<int?> _createCall({
    required FakeEventType kind,
    Duration? delay,
  }) async {
    setState(() => _isSaving = true);
    final (id, response) = await FakeCallService.startCall(
      delay: delay,
      captureVideo: _isVideo,
      kind: kind,
    );
    if (!mounted) return null;
    setState(() => _isSaving = false);

    if (id != null) return id;
    _showStartCallError(response);
    return null;
  }

  /// Why a call was refused (API guide, `POST /fake-calls`).
  void _showStartCallError(ApiResponse response) {
    // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
    if (response.code == ApiErrorCodes.noInternet ||
        response.statusCode == 401) {
      return;
    }

    if (response.code == ApiErrorCodes.upgradeRequired) {
      UpgradeRequiredSheet.show(
        context,
        message: response.message,
        isDarkMode: _isDarkMode,
      );
      return;
    }

    // The month's limit is used up: a message only, no upgrade screen.
    if (response.isMonthlyLimit) {
      AppBottomSheet.show(
        context: context,
        title: 'Monthly Limit Reached',
        subtitle: response.monthlyLimitMessage,
        primaryButtonText: 'Ok',
        isDarkMode: _isDarkMode,
      );
      return;
    }

    if (response.code == ApiErrorCodes.noContacts) {
      final navigator = Navigator.of(context);
      AppBottomSheet.show(
        context: context,
        title: 'No Contacts',
        subtitle: response.message.isEmpty
            ? 'Add an emergency contact before starting a fake call.'
            : response.message,
        primaryButtonText: 'Add Contacts',
        secondaryButtonText: 'Cancel',
        isDarkMode: _isDarkMode,
        onSecondaryPressed: () => navigator.pop(),
        onPrimaryPressed: () {
          navigator.pop(); // Close the sheet
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => AddContactsListScreen(isDarkMode: _isDarkMode),
            ),
          );
        },
      );
      return;
    }

    // contacts_not_confirmed, verification_required, … carry a message;
    // server errors never show their details.
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: response.isSuccess || response.statusCode >= 500
          ? 'Something went wrong!'
          : response.message,
      primaryButtonText: 'Ok',
      isDarkMode: _isDarkMode,
    );
  }

  Future<void> _onSetTimerPressed() async {
    if (!_ensureNotSharingLiveLocation()) return;
    if (!await _ensurePermissions()) return;
    if (!mounted) return;

    final kind = _eventType;
    final navigator = Navigator.of(context);
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Schedule Fake ${kind.label}',
      subtitle:
          '${switch (kind) {
            FakeEventType.call => 'Your fake call will ring',
            FakeEventType.alarm => 'Your fake alarm will ring',
            FakeEventType.event => 'Your fake event reminder will show',
          }} in $_timerLabel. Do you want to schedule it?',
      primaryButtonText: 'Confirm',
      secondaryButtonText: 'Cancel',
      isDarkMode: _isDarkMode,
      onPrimaryPressed: () => navigator.pop(true),
      onSecondaryPressed: () => navigator.pop(false),
    );
    if (confirmed != true || !mounted) return;

    final delay = _timerDelay;
    final fakeCallId = await _createCall(kind: kind, delay: delay);
    if (fakeCallId == null) return;
    final when = await FakeCallCoordinator.instance.schedule(
      delay: delay,
      fakeCallId: fakeCallId,
      kind: kind,
    );
    if (mounted) await _maybeShowBatteryTip();
    if (mounted) await _confirmScheduledAndHide(kind, when);
  }

  /// How long "Scheduled for …" shows before the app goes to the background.
  static const Duration _scheduledShownFor = Duration(milliseconds: 1500);

  /// "Fake call scheduled for 5:51 PM", then the app goes to the background
  /// (Android), so Ringaroos is not left on screen while the user waits.
  /// iOS does not allow that: the message only.
  Future<void> _confirmScheduledAndHide(
    FakeEventType kind,
    DateTime when,
  ) async {
    final time = TimeOfDay.fromDateTime(when).format(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Fake ${kind.label.toLowerCase()} scheduled for $time'),
          duration: _scheduledShownFor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    if (!Platform.isAndroid) return;
    await Future<void>.delayed(_scheduledShownFor);
    // Still on Home with the same call pending (not cancelled or started).
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    if (FakeCallCoordinator.instance.scheduledCallAt.value != when) return;
    await DeviceSettings.moveToBackground();
  }

  /// Shown once. Points the user to the device settings that aren't grantable
  /// in-app but are needed for the call to ring reliably: notification sound
  /// (some OEMs disable it by default) and, on aggressive OEMs, battery /
  /// auto-start. Never blocks scheduling.
  Future<void> _maybeShowBatteryTip() async {
    if (HiveService.backgroundSetupShown) return;
    await HiveService.setBackgroundSetupShown(true);
    if (!mounted) return;

    final navigator = Navigator.of(context);
    await AppBottomSheet.show(
      context: context,
      title: 'Make Sure Your Call Rings',
      subtitle:
          'Most phones are ready to go. Some phones block apps by default, '
          'so the fake call may stay silent or not show when your phone is '
          'locked.\n\n'
          'If that happens, tap Open Settings and turn on:\n'
          '• Notification sound\n'
          '• Show on Lock screen\n'
          '• Auto-start / no battery restrictions\n\n'
          "Can't find an option? It may be under \"Other permissions\", or "
          "your phone doesn't need it.",
      primaryButtonText: 'Open Settings',
      secondaryButtonText: 'Got It',
      isDarkMode: _isDarkMode,
      onPrimaryPressed: () {
        navigator.pop();
        // This app's settings page; the options above are all reachable
        // from there on every brand.
        openAppSettings();
      },
      onSecondaryPressed: () => navigator.pop(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _isDarkMode ? const Color(0xFF1B1B1B) : AppColor.white;

    return LoadingOverlay(
      isLoading: _isSaving || _isRefreshing,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  // Top part at the top, live location and Photo / Video at the
                  // bottom; scrolls when the screen is too short. (No
                  // IntrinsicHeight: it measured wrapping text too short
                  // and made the column overflow.)
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HomeHeader(
                            isDarkMode: _isDarkMode,
                            onThemeToggle: _toggleTheme,
                          ),
                          SizedBox(height: 1.5.h),
                          FakeEventTypeToggle(
                            isDarkMode: _isDarkMode,
                            selected: _eventType,
                            onChanged: _onEventTypeChanged,
                          ),
                          SizedBox(height: 3.h),
                          TimerCircle(
                            isDarkMode: _isDarkMode,
                            inSeconds: _timerInSeconds,
                            selectedValue: _selectedTimer,
                            onChanged: (value) {
                              setState(() {
                                _selectedTimer = value;
                              });
                            },
                          ),
                          SizedBox(height: 4.5.h),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              HomeActionButton(
                                icon: CupertinoIcons.clock,
                                label: 'Set ${_eventType.label} Timer',
                                isDarkMode: _isDarkMode,
                                onTap: _onSetTimerPressed,
                              ),
                              SizedBox(width: 12.w),
                              HomeActionButton(
                                icon: _eventType.icon,
                                label: switch (_eventType) {
                                  FakeEventType.call => 'Call Now',
                                  FakeEventType.alarm => 'Ring Now',
                                  FakeEventType.event => 'Notify Now',
                                },
                                isDarkMode: _isDarkMode,
                                isPrimary: true,
                                onTap: _onStartNowPressed,
                              ),
                            ],
                          ),
                          // Only while a scheduled call is pending; hidden once
                          // it rings or is cancelled.
                          ValueListenableBuilder<DateTime?>(
                            valueListenable:
                                FakeCallCoordinator.instance.scheduledCallAt,
                            builder: (context, when, _) {
                              if (when == null ||
                                  !when.isAfter(DateTime.now())) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: EdgeInsets.only(top: 3.h),
                                child: Column(
                                  children: [
                                    Text(
                                      '${FakeCallCoordinator.instance.scheduledKind.label} '
                                      'scheduled for ${_formatTime(when)}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                            (_isDarkMode
                                                    ? AppColor.white
                                                    : AppColor.black)
                                                .withValues(alpha: 0.7),
                                      ),
                                    ),
                                    SizedBox(height: 1.h),
                                    SizedBox(
                                      width: 70.w,
                                      child: AppOutlinedButton(
                                        text:
                                            'Cancel Scheduled '
                                            '${FakeCallCoordinator.instance.scheduledKind.label}',
                                        textColor: AppColor.primary,
                                        borderColor: AppColor.primary,
                                        onPressed: _onCancelScheduledCall,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          // While an answered call's alert is still being sent
                          // (`async=1`); the result opens as a message.
                          ValueListenableBuilder<int>(
                            valueListenable:
                                AlertDispatchTracker.instance.sendingCount,
                            builder: (context, count, _) {
                              if (count == 0) return const SizedBox.shrink();
                              final color =
                                  (_isDarkMode
                                          ? AppColor.white
                                          : AppColor.black)
                                      .withValues(alpha: 0.7);
                              return Padding(
                                padding: EdgeInsets.only(top: 2.h),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: color,
                                      ),
                                    ),
                                    SizedBox(width: 2.w),
                                    Text(
                                      count == 1
                                          ? 'Sending alert…'
                                          : 'Sending $count alerts…',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: color,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: 2.5.h),
                          _buildLiveLocationSection(),
                          SizedBox(height: 3.5.h),
                          MediaToggle(
                            isDarkMode: _isDarkMode,
                            isVideo: _isVideo,
                            onChanged: _onCaptureModeChanged,
                          ),
                          SizedBox(height: 3.h),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDurationPresets(Color textColor) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: HiveService.trackingMinutePresets.map((minutes) {
        final selected = _trackingMinutes == minutes;
        return GestureDetector(
          onTap: () => _onSelectTrackingMinutes(minutes),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? AppColor.primary
                  : textColor.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              formatTrackingDuration(minutes),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? AppColor.white : textColor,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLiveLocationSection() {
    final textColor = _isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = textColor.withValues(alpha: 0.65);
    final cardColor = _isDarkMode
        ? const Color(0xFF262626)
        : const Color(0xFFF6F6F6);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: ValueListenableBuilder<LiveTrackingState?>(
        valueListenable: LiveLocationService.instance.state,
        builder: (context, tracking, _) {
          // 1. Active sharing: show ONLY the active banner + Stop sharing.
          if (tracking != null && tracking.active) {
            final durationText = formatTrackingDuration(
              tracking.durationMinutes ?? _trackingMinutes,
            );
            final expiresLocal = tracking.expiresAt?.toLocal();
            final endsAtText = expiresLocal != null
                ? 'Ends at ${_formatTime(expiresLocal)}'
                : null;

            return Container(
              padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.2.h),
              decoration: BoxDecoration(
                color: AppColor.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColor.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.my_location,
                    color: AppColor.primary,
                    size: 18,
                  ),
                  SizedBox(width: 2.5.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sharing your location',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        SizedBox(height: 0.3.h),
                        Text(
                          endsAtText != null
                              ? 'Sharing for $durationText • $endsAtText'
                              : 'Sharing for $durationText',
                          style: TextStyle(fontSize: 12, color: subtextColor),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _isUpdatingTracking ? null : _onStopSharing,
                    child: _isUpdatingTracking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColor.primary,
                            ),
                          )
                        : const Text(
                            'Stop sharing',
                            style: TextStyle(
                              color: AppColor.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            );
          }

          // 2. Open alert where user never started live location:
          //    show card with title, duration presets, and Start sharing button
          //    (no switch).
          if (tracking != null && tracking.canStartSharing) {
            return Container(
              padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.4.h),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: textColor.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColor.primary,
                        size: 20,
                      ),
                      SizedBox(width: 2.5.w),
                      Expanded(
                        child: Text(
                          'Share live location for your previous alert',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                      ),
                      // Dismiss: forget the previous alert and show the
                      // default switch card again.
                      IconButton(
                        tooltip: 'Close',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close, size: 20, color: textColor),
                        onPressed: _isUpdatingTracking
                            ? null
                            : LiveLocationService.instance.clearAlert,
                      ),
                    ],
                  ),
                  SizedBox(height: 1.h),
                  _buildDurationPresets(textColor),
                  SizedBox(height: 1.2.h),
                  SizedBox(
                    width: double.infinity,
                    child: AppOutlinedButton(
                      text: _isUpdatingTracking
                          ? 'Starting sharing…'
                          : 'Start sharing',
                      textColor: AppColor.primary,
                      borderColor: AppColor.primary,
                      onPressed: _isUpdatingTracking
                          ? null
                          : () => _onStartSharing(tracking.alertId),
                    ),
                  ),
                ],
              ),
            );
          }

          // 3. Default pre-call card: switch + duration presets.
          return Container(
            padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.h),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: textColor.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: AppColor.primary,
                      size: 20,
                    ),
                    SizedBox(width: 2.5.w),
                    Expanded(
                      child: Text(
                        'Share my live location with my contacts',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: _shareLiveLocation,
                      activeTrackColor: AppColor.primary,
                      onChanged: _onToggleHomeLiveLocation,
                    ),
                  ],
                ),
                SizedBox(height: 0.8.h),
                _buildDurationPresets(textColor),
              ],
            ),
          );
        },
      ),
    );
  }
}
