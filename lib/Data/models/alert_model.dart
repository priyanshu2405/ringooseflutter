/// One alert, from `GET /alerts/{id}`, e.g. `{ "id": 21, "dispatch_status":
/// "sent", "dispatch_code": null, "dispatch_log": [...], ... }`. Only the
/// fields the app uses are read.
class AlertModel {
  const AlertModel({
    required this.id,
    this.status,
    this.resolvedAt,
    this.dispatchStatus,
    this.dispatchCode,
    this.dispatchLog = const [],
    this.tracking,
  });

  final int id;
  final String? status;
  final DateTime? resolvedAt;

  /// `sending`, `sent`, `partial` (some contacts blocked by the plan) or
  /// `failed`.
  final String? dispatchStatus;

  /// Why it failed: `upgrade_required`, `monthly_limit_reached`,
  /// `delivery_failed`, `no_active_contacts`, `server_error`.
  final String? dispatchCode;

  /// One entry per contact and channel; null on the server while sending.
  final List<AlertDispatchEntry> dispatchLog;

  /// Live location tracking state for this alert, if returned by the server.
  final LiveTrackingModel? tracking;

  bool get isSending => dispatchStatus == 'sending';
  bool get isFailed => dispatchStatus == 'failed';
  bool get isResolved => resolvedAt != null || status == 'resolved';

  /// Contacts reached on at least one channel, in log order.
  List<String> get reachedContacts => {
    for (final entry in dispatchLog)
      if (entry.sent) entry.contact,
  }.toList();

  /// Entries that were not sent (e.g. an unconfirmed phone number).
  List<AlertDispatchEntry> get missed =>
      dispatchLog.where((entry) => !entry.sent).toList();

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    final rawLog = json['dispatch_log'];
    final rawTracking = json['tracking'];
    return AlertModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString(),
      resolvedAt: json['resolved_at'] is String
          ? DateTime.tryParse(json['resolved_at'] as String)
          : null,
      dispatchStatus: json['dispatch_status']?.toString(),
      dispatchCode: json['dispatch_code']?.toString(),
      dispatchLog: rawLog is List
          ? rawLog
                .whereType<Map<String, dynamic>>()
                .map(AlertDispatchEntry.fromJson)
                .toList()
          : const [],
      tracking: rawTracking is Map<String, dynamic>
          ? LiveTrackingModel.fromJson(rawTracking)
          : null,
    );
  }
}

/// Live location sharing state returned in `answered`, `POST /alerts/{id}/tracking`,
/// `DELETE /alerts/{id}/tracking`, and `GET /alerts/{id}`.
class LiveTrackingModel {
  const LiveTrackingModel({
    required this.active,
    this.status,
    this.url,
    this.expiresAt,
    this.durationMinutes,
  });

  final bool active;

  /// `active`, `stopped`, `expired`, or `null` if sharing was never on.
  final String? status;
  final String? url;
  final DateTime? expiresAt;
  final int? durationMinutes;

  bool get isExpired =>
      expiresAt != null && !DateTime.now().toUtc().isBefore(expiresAt!.toUtc());

  factory LiveTrackingModel.fromJson(Map<String, dynamic> json) {
    final rawExpires = json['expires_at'];
    return LiveTrackingModel(
      active: json['active'] == true,
      status: json['status']?.toString(),
      url: json['url']?.toString(),
      expiresAt: rawExpires is String ? DateTime.tryParse(rawExpires) : null,
      durationMinutes: (json['duration_minutes'] as num?)?.toInt(),
    );
  }
}

/// `dispatch_log` entry: `{ "sent": false, "channel": "sms", "contact":
/// "Imdadul 2", "detail": "Not sent: this contact's phone number has not
/// been confirmed yet." }`.
class AlertDispatchEntry {
  const AlertDispatchEntry({
    required this.contact,
    required this.channel,
    required this.sent,
    this.detail,
  });

  final String contact;

  /// `sms`, `email` or `whatsapp`.
  final String channel;
  final bool sent;

  /// The reason when not sent. When sent it holds internal ids (e.g. the
  /// Twilio sid), so it is never shown.
  final String? detail;

  String get channelLabel => switch (channel) {
    'sms' => 'SMS',
    'email' => 'email',
    'whatsapp' => 'WhatsApp',
    _ => channel,
  };

  factory AlertDispatchEntry.fromJson(Map<String, dynamic> json) {
    return AlertDispatchEntry(
      contact: json['contact']?.toString() ?? 'A contact',
      channel: json['channel']?.toString() ?? '',
      sent: json['sent'] == true,
      detail: json['detail']?.toString(),
    );
  }
}
