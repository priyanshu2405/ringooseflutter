import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

/// Result of a capture session: photo paths OR a single video path.
class EvidenceResult {
  const EvidenceResult({this.photoPaths = const [], this.videoPath});

  final List<String> photoPaths;
  final String? videoPath;

  bool get isVideo => videoPath != null;
}

/// Captures photos or a short video from the back camera with the flash off,
/// as the fake-call flow requires. The UI owns the [CameraController] so it
/// can show a live preview; this class only drives the capture sequence.
class EvidenceRecorder {
  const EvidenceRecorder._();

  /// Seconds between each of the 3 photos.
  static const Duration photoInterval = Duration(seconds: 2);

  /// Length of the recorded video.
  static const Duration videoDuration = Duration(seconds: 5);

  /// Takes 3 photos, one every [photoInterval]. The first is taken
  /// immediately so the user is not left waiting on a blank screen.
  /// [onPhotoTaken] gets the number taken so far, for the screen only.
  ///
  /// [isCancelled] (the user declined): stops before the next photo.
  static Future<EvidenceResult> capturePhotos(
    CameraController controller, {
    ValueChanged<int>? onPhotoTaken,
    bool Function()? isCancelled,
  }) async {
    final paths = <String>[];
    for (var i = 0; i < 3; i++) {
      if (i > 0) await _wait(photoInterval, isCancelled);
      if (isCancelled?.call() ?? false) break;
      try {
        final file = await controller.takePicture();
        paths.add(file.path);
        onPhotoTaken?.call(paths.length);
      } catch (e) {
        debugPrint('EvidenceRecorder: photo ${i + 1} failed: $e');
      }
    }
    return EvidenceResult(photoPaths: paths);
  }

  /// Records a [videoDuration] clip with sound. [onRecordingStarted] and
  /// [onRecordingStopped] are for the screen only.
  ///
  /// [isCancelled] (the user declined): stops the recording early and
  /// deletes it.
  static Future<EvidenceResult> captureVideo(
    CameraController controller, {
    VoidCallback? onRecordingStarted,
    VoidCallback? onRecordingStopped,
    bool Function()? isCancelled,
  }) async {
    try {
      await controller.startVideoRecording();
      onRecordingStarted?.call();
      await _wait(videoDuration, isCancelled);
      final file = await controller.stopVideoRecording();
      if (isCancelled?.call() ?? false) {
        await deleteEvidenceFiles(EvidenceResult(videoPath: file.path));
        return const EvidenceResult();
      }
      onRecordingStopped?.call();
      return EvidenceResult(videoPath: file.path);
    } catch (e) {
      debugPrint('EvidenceRecorder: video failed: $e');
      return const EvidenceResult();
    }
  }

  /// Waits [duration], returning early once [isCancelled] is true.
  static Future<void> _wait(
    Duration duration,
    bool Function()? isCancelled,
  ) async {
    if (isCancelled == null) return Future<void>.delayed(duration);
    const step = Duration(milliseconds: 100);
    final end = DateTime.now().add(duration);
    while (!isCancelled() && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(step);
    }
  }

  /// Builds a back-camera controller with the flash kept off.
  static Future<CameraController?> createController({
    required bool recordAudio,
  }) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return null;
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.medium,
      enableAudio: recordAudio,
    );
    await controller.initialize();
    try {
      await controller.setFlashMode(FlashMode.off);
    } catch (_) {}
    return controller;
  }
}

/// Deletes temporary capture files once they have been sent.
Future<void> deleteEvidenceFiles(EvidenceResult result) async {
  final paths = [
    ...result.photoPaths,
    if (result.videoPath != null) result.videoPath!,
  ];
  for (final path in paths) {
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } catch (_) {}
  }
}
