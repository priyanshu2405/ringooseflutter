import 'dart:math';

import '../Data/models/fake_event_type.dart';
import '../Utils/hive_service.dart';

/// A ready-made event reminder: its title and the line under it.
class FakeEventPreset {
  const FakeEventPreset(this.title, this.body);

  final String title;
  final String body;
}

/// What a fake alarm or event is called (Settings → Alarm & Event Names),
/// so it looks like the user's own reminder rather than the same one every
/// time. Stored on the phone only.
///
/// A choice is null (the default), [random] (a different preset each time)
/// or the name itself: a preset or the user's own text.
class FakeEventNames {
  const FakeEventNames._();

  /// Stored for "A different one each time".
  static const String random = '*random*';

  /// The longest name of the user's own.
  static const int maxLength = 40;

  static const String defaultAlarmLabel = 'Wake up';

  static const FakeEventPreset defaultEvent = FakeEventPreset(
    'Team Meeting',
    'Starts in 5 minutes · Conference Room B',
  );

  static const List<String> alarmPresets = [
    defaultAlarmLabel,
    'Take medication',
    'Pick up the kids',
    'Leave for work',
    'Meeting reminder',
    'Call back',
  ];

  static const List<FakeEventPreset> eventPresets = [
    defaultEvent,
    FakeEventPreset("Doctor's Appointment", 'Starts in 15 minutes'),
    FakeEventPreset('Dentist Appointment', 'Starts in 15 minutes'),
    FakeEventPreset('Pick up the kids', 'School gate · in 10 minutes'),
    FakeEventPreset('Call with Mum', 'Starts in 5 minutes'),
    FakeEventPreset('Babysitter leaves', 'In 15 minutes'),
  ];

  /// The line under an event title of the user's own.
  static const String customEventBody = 'Starts in 5 minutes';

  /// The alarm's label for [choice] ([random] picks one of [alarmPresets]).
  static String alarmLabelFor(String? choice, {Random? rng}) {
    if (choice == null || choice.trim().isEmpty) return defaultAlarmLabel;
    if (choice == random) {
      return alarmPresets[(rng ?? Random()).nextInt(alarmPresets.length)];
    }
    return choice.trim();
  }

  /// The event's title and text for [choice].
  static FakeEventPreset eventFor(String? choice, {Random? rng}) {
    if (choice == null || choice.trim().isEmpty) return defaultEvent;
    if (choice == random) {
      return eventPresets[(rng ?? Random()).nextInt(eventPresets.length)];
    }
    final title = choice.trim();
    for (final preset in eventPresets) {
      if (preset.title == title) return preset;
    }
    return FakeEventPreset(title, customEventBody);
  }

  /// The notification title and text for a [kind] that is about to be
  /// posted, from the user's settings. A call shows the caller's name.
  static FakeEventPreset labelFor(
    FakeEventType kind, {
    required String callerName,
    Random? rng,
  }) {
    return switch (kind) {
      FakeEventType.call => FakeEventPreset('Incoming call', callerName),
      FakeEventType.alarm => FakeEventPreset(
        'Alarm',
        alarmLabelFor(HiveService.alarmLabelChoice, rng: rng),
      ),
      FakeEventType.event => eventFor(HiveService.eventTitleChoice, rng: rng),
    };
  }

  /// `title\nbody`, as kept in Hive.
  static String encode(FakeEventPreset label) =>
      '${label.title}\n${label.body}';

  static FakeEventPreset? decode(String? value) {
    if (value == null) return null;
    final at = value.indexOf('\n');
    if (at < 0) return FakeEventPreset(value, '');
    return FakeEventPreset(value.substring(0, at), value.substring(at + 1));
  }
}
