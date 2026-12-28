import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/alert_model.dart';
import '../Utils/hive_service.dart';

/// Snapshot of live location sharing for the current open alert.
class LiveTrackingState {
  const LiveTrackingState({
    required this.alertId,
    required this.active,
    this.isResolved = false,
    this.url,
    this.expiresAt,
    this.durationMinutes,
    this.status,
  });

  final int alertId;
  final bool active;
  final bool isResolved;
  final String? url;
  final DateTime? expiresAt;
  final int? durationMinutes;
  final String? status;

  bool get isExpired =>
      expiresAt != null && !DateTime.now().toUtc().isBefore(expiresAt!.toUtc());

  /// True only when an alert is open and live sharing was never started for it.
  bool get canStartSharing =>
      alertId > 0 && !active && !isResolved && status == null;

  Map<String, dynamic> toJson() => {
    'alertId': alertId,
    'active': active,
    'isResolved': isResolved,
    if (url != null) 'url': url,
    if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
    if (durationMinutes != null) 'durationMinutes': durationMinutes,
    if (status != null) 'status': status,
  };

  factory LiveTrackingState.fromJson(Map<String, dynamic> json) {
    final rawExpires = json['expiresAt'];
    return LiveTrackingState(
      alertId: (json['alertId'] as num?)?.toInt() ?? 0,
      active: json['active'] == true,
      isResolved: json['isResolved'] == true,
      url: json['url']?.toString(),
      expiresAt: rawExpires is String ? DateTime.tryParse(rawExpires) : null,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
      status: json['status']?.toString(),
    );
  }
}

/// Formats a tracking duration in minutes as `15 min`, `1 h`, `2 h`, etc.
String formatTrackingDuration(int minutes) {
  if (minutes >= 60 && minutes % 60 == 0) {
    return '${minutes ~/ 60} h';
  }
  return '$minutes min';
}

/// Manages live location sharing (`POST/DELETE /alerts/{id}/tracking` and
/// `POST /alerts/{id}/locations`) while the app is open, minimized, or
/// screen-locked.
class LiveLocationService {
  LiveLocationService._();

  static final LiveLocationService instance = LiveLocationService._();

  static const Duration _sendInterval = Duration(seconds: 20);
  static const int _maxBatchSize = 50;

  final ValueNotifier<LiveTrackingState?> state = ValueNotifier(null);

  StreamSubscription<Position>? _positionSub;
  Timer? _expiryTimer;
  DateTime? _lastSentAt;
  bool _isUploading = false;

  /// Restores persisted state from Hive (no network, no permission prompt);
  /// [syncFromServer] runs after the first frame.
  Future<void> init() async {
    final saved = HiveService.liveTrackingState;
    if (saved != null) {
      final restored = LiveTrackingState.fromJson(saved);
      if (restored.alertId > 0 && !restored.isResolved) {
        state.value = restored;
      }
    } else if (HiveService.activeAlertId != null) {
      state.value = LiveTrackingState(
        alertId: HiveService.activeAlertId!,
        active: false,
      );
    }
  }

  /// Syncs the current open alert's tracking state via `GET /alerts/{id}`.
  Future<void> syncFromServer() async {
    if (HiveService.accessToken.isEmpty) return;
    final alertId = state.value?.alertId ?? HiveService.activeAlertId;
    if (alertId == null || alertId <= 0) return;

    final response = await ApiFun.get(ApiConstants.alert(alertId));
    final data = response.data;
    if (!response.isSuccess || data is! Map<String, dynamic>) return;

    final alertMap = data['alert'] is Map<String, dynamic>
        ? data['alert'] as Map<String, dynamic>
        : data;
    final alert = AlertModel.fromJson(alertMap);

    final tracking = alert.tracking;
    if (alert.isResolved ||
        (tracking != null && !tracking.active && tracking.status != null)) {
      await clearAlert();
      return;
    }

    final shouldBeActive =
        tracking != null && tracking.active && !tracking.isExpired;

    final next = LiveTrackingState(
      alertId: alertId,
      active: shouldBeActive,
      url: tracking?.url,
      expiresAt: tracking?.expiresAt,
      durationMinutes: tracking?.durationMinutes,
      status: tracking?.status,
    );
    await _saveState(next);

    if (shouldBeActive) {
      await _startLocationStream(next);
    } else {
      await _stopLocationStream();
    }
  }

  /// Processes the response of `POST /fake-calls/{id}/answered` (`200` or
  /// `202` with `async=1`).
  Future<void> handleAnsweredResponse(Map<String, dynamic> data) async {
    final alertMap = data['alert'] is Map<String, dynamic>
        ? data['alert'] as Map<String, dynamic>
        : null;
    final rawId = data['alert_id'] ?? alertMap?['id'];
    final alertId = (rawId as num?)?.toInt();
    if (alertId == null || alertId <= 0) return;

    final rawTracking = data['tracking'] ?? alertMap?['tracking'];
    final tracking = rawTracking is Map<String, dynamic>
        ? LiveTrackingModel.fromJson(rawTracking)
        : null;
    final newIsSharing =
        tracking != null && tracking.active && !tracking.isExpired;

    // A new call while an earlier alert is still sharing (allowed since
    // Dec 2026). The phone follows one session at a time:
    //  - the new alert shares too: its contacts get the new link, so the old
    //    session is ended and this one followed;
    //  - it doesn't: the earlier sharing simply carries on.
    final previous = state.value;
    final previousSharing =
        previous != null &&
        previous.active &&
        !previous.isExpired &&
        previous.alertId != alertId;
    if (previousSharing) {
      if (!newIsSharing) return;
      await _stopLocationStream();
      unawaited(
        ApiFun.deleteQuietly(
          ApiConstants.alertTracking(previous.alertId),
        ).then((_) {}, onError: (_) {}),
      );
    }

    await HiveService.setActiveAlertId(alertId);

    if (tracking != null) {
      if (!tracking.active && tracking.status != null) {
        await clearAlert();
        return;
      }
      final shouldBeActive = tracking.active && !tracking.isExpired;
      final next = LiveTrackingState(
        alertId: alertId,
        active: shouldBeActive,
        url: tracking.url,
        expiresAt: tracking.expiresAt,
        durationMinutes: tracking.durationMinutes,
        status: tracking.status,
      );
      await _saveState(next);
      if (shouldBeActive) {
        await _startLocationStream(next);
      } else {
        await _stopLocationStream();
      }
    } else {
      final next = LiveTrackingState(alertId: alertId, active: false);
      await _saveState(next);
      await _stopLocationStream();
    }
  }

  /// Starts sharing for an already-sent alert (`POST /alerts/{id}/tracking`).
  /// Returns `null` on success, or an error message if it failed.
  Future<String?> startForAlert(int alertId, {int? minutes}) async {
    final durationMinutes = minutes ?? HiveService.trackingMinutes;
    final response = await ApiFun.post(ApiConstants.alertTracking(alertId), {
      'minutes': durationMinutes,
    });
    final data = response.data;

    if (response.statusCode == 409) {
      final code = data is Map ? data['code']?.toString() : null;
      if (code == 'alert_resolved') {
        await clearAlert();
        return 'This alert has already been resolved.';
      }
    }

    if (!response.isSuccess || data is! Map<String, dynamic>) {
      return response.message.isEmpty
          ? 'Could not start live location sharing.'
          : response.message;
    }

    final rawTracking = data['tracking'];
    if (rawTracking is Map<String, dynamic>) {
      final tracking = LiveTrackingModel.fromJson(rawTracking);
      final next = LiveTrackingState(
        alertId: alertId,
        active: tracking.active,
        url: tracking.url,
        expiresAt: tracking.expiresAt,
        durationMinutes: tracking.durationMinutes ?? durationMinutes,
        status: tracking.status,
      );
      await HiveService.setActiveAlertId(alertId);
      await _saveState(next);
      if (tracking.active) {
        await _startLocationStream(next);
      }
    }
    return null;
  }

  /// Stops sharing for the current active alert (`DELETE /alerts/{id}/tracking`).
  /// Only clears active tracking once the server confirms it stopped.
  Future<String?> stop() async {
    final current = state.value;
    if (current == null || current.alertId <= 0) {
      await clearAlert();
      return null;
    }

    final response = await ApiFun.delete(
      ApiConstants.alertTracking(current.alertId),
    );
    if (!response.isSuccess &&
        response.statusCode != 404 &&
        response.statusCode != 409) {
      return response.message.isEmpty
          ? 'Could not stop live location sharing. Please try again.'
          : response.message;
    }

    await clearAlert();
    return null;
  }

  /// Log out: stops sharing on the server while the token still works (best
  /// effort), then stops it on the phone.
  Future<void> stopForLogout() async {
    if (state.value?.active == true) await stop();
    await clearAlert();
  }

  /// Clears the tracked alert (e.g. when the alert is resolved or logged out).
  Future<void> clearAlert() async {
    await _stopLocationStream();
    await HiveService.setActiveAlertId(null);
    await HiveService.setLiveTrackingState(null);
    await HiveService.setPendingLocationPoints(const []);
    state.value = null;
  }

  Future<void> _saveState(LiveTrackingState? next) async {
    state.value = next;
    await HiveService.setLiveTrackingState(next?.toJson());
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    return true;
  }

  Future<void> _startLocationStream(LiveTrackingState trackingState) async {
    if (_positionSub != null) return;
    if (trackingState.isExpired) {
      await _handleExpired();
      return;
    }

    final granted = await _ensureLocationPermission();
    if (!granted) return;

    _scheduleExpiryTimer(trackingState.expiresAt);

    final LocationSettings settings;
    if (!kIsWeb && Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        intervalDuration: _sendInterval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Ringaroos Live Location',
          notificationText:
              'Sharing your live location with your emergency contacts',
          enableWakeLock: true,
        ),
      );
    } else if (!kIsWeb && Platform.isIOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.other,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    } else {
      settings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      );
    }

    _positionSub = Geolocator.getPositionStream(locationSettings: settings)
        .listen(
          (position) => _onPosition(position),
          onError: (Object error) {
            debugPrint('LiveLocationService stream error: $error');
          },
        );
  }

  Future<void> _stopLocationStream() async {
    await _positionSub?.cancel();
    _positionSub = null;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _lastSentAt = null;
  }

  void _scheduleExpiryTimer(DateTime? expiresAt) {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    if (expiresAt == null) return;
    final remaining = expiresAt.toUtc().difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero) {
      unawaited(_handleExpired());
      return;
    }
    _expiryTimer = Timer(remaining, () => unawaited(_handleExpired()));
  }

  Future<void> _handleExpired() async {
    await clearAlert();
  }

  Future<void> _onPosition(Position position) async {
    final current = state.value;
    if (current == null || !current.active) {
      await _stopLocationStream();
      return;
    }
    if (current.isExpired) {
      await _handleExpired();
      return;
    }

    final now = DateTime.now().toUtc();
    if (_lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(seconds: 15)) {
      return;
    }
    _lastSentAt = now;

    final point = <String, dynamic>{
      'lat': position.latitude,
      'lng': position.longitude,
      if (position.accuracy.isFinite) 'accuracy': position.accuracy,
      'recorded_at': position.timestamp.toUtc().toIso8601String(),
    };

    final queue = List<Map<String, dynamic>>.from(
      HiveService.pendingLocationPoints,
    )..add(point);
    await HiveService.setPendingLocationPoints(queue);

    await _flushQueue(current.alertId);
  }

  Future<void> _flushQueue(int alertId) async {
    if (_isUploading) return;
    _isUploading = true;
    try {
      while (true) {
        final queue = List<Map<String, dynamic>>.from(
          HiveService.pendingLocationPoints,
        );
        if (queue.isEmpty) break;

        final batchCount = queue.length > _maxBatchSize
            ? _maxBatchSize
            : queue.length;
        final batch = queue.sublist(0, batchCount);

        final body = batch.length == 1
            ? batch.first
            : <String, dynamic>{'points': batch};

        final response = await ApiFun.post(
          ApiConstants.alertLocations(alertId),
          body,
        );

        if (response.statusCode == 409) {
          final code = response.data is Map
              ? response.data['code']?.toString()
              : null;
          if (code == 'tracking_not_active') {
            await clearAlert();
            break;
          }
        }

        if (response.isSuccess || response.statusCode == 422) {
          // Drop uploaded points (or invalid points on 422) and continue.
          final remaining = queue.sublist(batchCount);
          await HiveService.setPendingLocationPoints(remaining);
          if (remaining.isEmpty) break;
        } else {
          // Network or transient error: keep buffered for next tick.
          break;
        }
      }
    } finally {
      _isUploading = false;
    }
  }
}
