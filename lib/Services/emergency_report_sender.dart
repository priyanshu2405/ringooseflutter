import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Utils/hive_service.dart';
import 'evidence_recorder.dart';
import 'fake_call_service.dart';
import 'live_location_service.dart';
import 'media_compressor.dart';

/// Turns an answered fake call into the emergency alert: compresses the
/// captured media to the server limits, reads the location, and uploads it
/// with `POST /fake-calls/{id}/answered`. The server adds the user's custom
/// message and sends the alert to the contacts.
class EmergencyReportSender {
  const EmergencyReportSender._();

  /// App-side code: the user declined before the answered call was made.
  static const String answerCancelled = 'answer_cancelled';

  /// [position] is [currentPosition], started before the capture so the
  /// location is read while the camera works.
  ///
  /// [beforeAnswer] runs right before `POST /fake-calls/{id}/answered`;
  /// returning false (the user declined meanwhile) skips it and returns
  /// [answerCancelled].
  static Future<ApiResponse> send({
    required int fakeCallId,
    required EvidenceResult evidence,
    required Future<Position?> position,
    bool Function()? beforeAnswer,
  }) async {
    final capturedAt = DateTime.now();

    // Compress; keep track of the new files so they can be deleted after.
    final compressed = <String>[];
    String? videoPath;
    final photoPaths = <String>[];

    if (evidence.isVideo) {
      videoPath = await MediaCompressor.compressVideo(evidence.videoPath!);
      if (videoPath == null) return _tooLarge('video', 30);
      if (videoPath != evidence.videoPath) compressed.add(videoPath);
    } else {
      for (final path in evidence.photoPaths.take(3)) {
        final photo = await MediaCompressor.compressPhoto(path);
        if (photo == null) {
          await MediaCompressor.cleanUp(compressed);
          return _tooLarge('photo', 10);
        }
        photoPaths.add(photo);
        if (photo != path) compressed.add(photo);
      }
    }

    await _logSizes(
      isVideo: evidence.isVideo,
      originals: evidence.isVideo
          ? [evidence.videoPath!]
          : evidence.photoPaths.take(3).toList(),
      uploads: videoPath != null ? [videoPath] : photoPaths,
    );

    final location = await position;

    // Last chance to decline: once this returns true the call is answered
    // and can no longer be declined (never both APIs for one call).
    if (beforeAnswer != null && !beforeAnswer()) {
      await MediaCompressor.cleanUp(compressed);
      return const ApiResponse(statusCode: 0, code: answerCancelled);
    }

    final shareLive =
        HiveService.homeShareLiveLocation ??
        HiveService.userProfile?.shareLiveLocation;
    final response = await FakeCallService.answerCall(
      id: fakeCallId,
      photoPaths: photoPaths,
      videoPath: videoPath,
      lat: location?.latitude,
      lng: location?.longitude,
      capturedAt: capturedAt,
      shareLiveLocation: shareLive,
      trackingMinutes: HiveService.trackingMinutes,
    );
    await MediaCompressor.cleanUp(compressed);
    if (response.isSuccess && response.data is Map<String, dynamic>) {
      await LiveLocationService.instance.handleAnsweredResponse(
        response.data as Map<String, dynamic>,
      );
    }
    return response;
  }

  /// Debug log of each file's size before and after compression, e.g.
  /// `---- Upload photo 1/3: 2.41 MB → 0.38 MB (limit 10 MB)`.
  static Future<void> _logSizes({
    required bool isVideo,
    required List<String> originals,
    required List<String> uploads,
  }) async {
    if (!kDebugMode) return;
    final limitMb = isVideo ? 30 : 10;
    var total = 0;
    for (var i = 0; i < uploads.length; i++) {
      final before = i < originals.length ? await _size(originals[i]) : 0;
      final after = await _size(uploads[i]);
      total += after;
      debugPrint(
        '---- Upload ${isVideo ? 'video' : 'photo ${i + 1}/${uploads.length}'}: '
        '${_mb(before)} → ${_mb(after)} (limit $limitMb MB)',
      );
    }
    debugPrint('---- Upload total: ${_mb(total)}');
  }

  static Future<int> _size(String path) async {
    try {
      return await File(path).length();
    } catch (_) {
      return 0;
    }
  }

  static String _mb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';

  /// Not sent: the server would reject the file anyway (422).
  static ApiResponse _tooLarge(String kind, int limitMb) {
    return ApiResponse(
      statusCode: 0,
      code: ApiErrorCodes.validationFailed,
      message: 'The $kind is larger than $limitMb MB and could not be sent.',
    );
  }

  /// The device location, or null when it is off or not allowed.
  static Future<Position?> currentPosition() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return await Geolocator.getLastKnownPosition();
      }
      return await Geolocator.getCurrentPosition();
    } catch (e) {
      debugPrint('EmergencyReportSender: location failed: $e');
      return null;
    }
  }
}
