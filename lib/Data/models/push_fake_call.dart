import 'fake_event_type.dart';

/// A `fake_call` push: the server's backup for a scheduled call, sent about a
/// minute before it is due (see the backend's `FakeCallPusher`). Every value
/// arrives as a string.
class PushFakeCall {
  const PushFakeCall({
    required this.id,
    required this.kind,
    required this.callerName,
    required this.scheduledAt,
  });

  /// A call this late is over (the app treats it as missed after the same
  /// time), so a push that arrives later must not ring it.
  static const Duration missedAfter = Duration(minutes: 2);

  final int id;
  final FakeEventType kind;
  final String callerName;
  final DateTime scheduledAt;

  /// Null when [data] is not a usable `fake_call` push.
  static PushFakeCall? tryParse(Map<String, dynamic> data) {
    if (data['type'] != 'fake_call') return null;
    final id = int.tryParse('${data['fake_call_id'] ?? ''}');
    final at = DateTime.tryParse('${data['scheduled_at'] ?? ''}');
    if (id == null || at == null) return null;
    final name = '${data['caller_name'] ?? ''}'.trim();
    return PushFakeCall(
      id: id,
      kind: FakeEventType.fromApi('${data['kind'] ?? ''}'),
      callerName: name.isEmpty ? 'Unknown caller' : name,
      scheduledAt: at.toLocal(),
    );
  }

  bool isMissed(DateTime now) => now.difference(scheduledAt) > missedAfter;

  /// When to ring: at the scheduled time, or straight away if that has passed.
  DateTime ringAt(DateTime now) => scheduledAt.isAfter(now)
      ? scheduledAt
      : now.add(const Duration(seconds: 2));
}
