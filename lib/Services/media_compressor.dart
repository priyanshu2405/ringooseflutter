import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:video_compress/video_compress.dart';

/// Shrinks captured media to fit the upload limits of
/// `POST /fake-calls/{id}/answered`: photos up to 10 MB each, a video up to
/// 30 MB.
///
/// A compressed file is used only when it is smaller than the original, so
/// compression can never make an upload bigger. Each method returns the path
/// to upload, or null when the file still exceeds the limit (the server
/// would reject it with 422).
class MediaCompressor {
  const MediaCompressor._();

  static const int maxPhotoBytes = 10 * 1024 * 1024;
  static const int maxVideoBytes = 30 * 1024 * 1024;

  /// Photos are always re-encoded as JPEG (quality 80, long side scaled
  /// towards 1920 px), which cuts upload time on a slow connection.
  static Future<String?> compressPhoto(String path) async {
    final original = File(path);
    final originalSize = await original.length();
    var bestPath = path;
    var bestSize = originalSize;

    try {
      final target =
          '${original.parent.path}/ringaroos_'
          '${DateTime.now().microsecondsSinceEpoch}.jpg';
      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        target,
        quality: 80,
        minWidth: 1920,
        minHeight: 1920,
        format: CompressFormat.jpeg,
      );
      if (result != null) {
        final size = await result.length();
        if (size < bestSize) {
          bestPath = result.path;
          bestSize = size;
        } else {
          await _deleteQuietly(result.path);
        }
      }
    } catch (e) {
      debugPrint('MediaCompressor: photo compression failed: $e');
    }

    debugPrint('MediaCompressor: photo $originalSize → $bestSize bytes');
    return bestSize <= maxPhotoBytes ? bestPath : null;
  }

  /// A short clip is normally well under the limit, so it is re-encoded only
  /// when it is too big (re-encoding takes seconds, which would delay the
  /// alert).
  static Future<String?> compressVideo(String path) async {
    final originalSize = await File(path).length();
    if (originalSize <= maxVideoBytes) return path;

    try {
      final info = await VideoCompress.compressVideo(
        path,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );
      final file = info?.file;
      if (file != null) {
        final size = await file.length();
        debugPrint('MediaCompressor: video $originalSize → $size bytes');
        if (size < originalSize && size <= maxVideoBytes) return file.path;
      }
    } catch (e) {
      debugPrint('MediaCompressor: video compression failed: $e');
    }
    return null;
  }

  /// Removes the compressed copies once they have been uploaded.
  static Future<void> cleanUp(List<String> compressedPaths) async {
    for (final path in compressedPaths) {
      await _deleteQuietly(path);
    }
    try {
      await VideoCompress.deleteAllCache();
    } catch (_) {}
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } catch (_) {}
  }
}
