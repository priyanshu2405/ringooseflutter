import 'package:flutter/foundation.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

import '../Utils/hive_service.dart';

/// One of the ringtones bundled with the app (`assets/ringtones/<id>.mp3`).
/// The id is what `PATCH /me {"ringtone": ...}` saves; new tones from the
/// client replace the files and keep the ids.
class AppRingtone {
  const AppRingtone(this.id, this.title);

  final String id;
  final String title;

  String get asset => 'assets/ringtones/$id.mp3';

  /// The notification's copy of the file: `res/raw/<soundName>.mp3` on
  /// Android, `<soundName>.caf` in the Runner bundle on iOS.
  String get soundName => 'ringtone_$id';
}

/// The fake call's ringtone (Settings → Choose Ringtone): the phone's own
/// ringtone by default, or one of the bundled [ringtones].
class RingtoneService {
  const RingtoneService._();

  static const List<AppRingtone> ringtones = [
    AppRingtone('classic', 'Classic'),
    AppRingtone('digital', 'Digital'),
    AppRingtone('chime', 'Chime'),
    AppRingtone('retro', 'Retro'),
  ];

  /// The chosen ringtone, or null for the phone's default. An id this app
  /// version doesn't have also falls back to the default, so the call never
  /// rings silently.
  static AppRingtone? get selected => byId(HiveService.selectedRingtone);

  static AppRingtone? byId(String? id) {
    for (final ringtone in ringtones) {
      if (ringtone.id == id) return ringtone;
    }
    return null;
  }

  /// Rings the in-app call screen, looping, on the alarm stream (so it is
  /// heard on a locked phone).
  static void playForCall() => _play(selected, looping: true, asAlarm: true);

  /// A short listen on Choose Ringtone (null = the phone's ringtone).
  static void preview(AppRingtone? ringtone) =>
      _play(ringtone, looping: false, asAlarm: false);

  static void _play(
    AppRingtone? ringtone, {
    required bool looping,
    required bool asAlarm,
  }) {
    try {
      if (ringtone == null) {
        FlutterRingtonePlayer().playRingtone(
          looping: looping,
          volume: 1.0,
          asAlarm: asAlarm,
        );
        return;
      }
      FlutterRingtonePlayer().play(
        fromAsset: ringtone.asset,
        looping: looping,
        volume: 1.0,
        asAlarm: asAlarm,
      );
    } catch (e) {
      debugPrint('RingtoneService: could not play ${ringtone?.id}: $e');
    }
  }

  static void stop() {
    try {
      FlutterRingtonePlayer().stop();
    } catch (_) {}
  }
}
