/// One emergency contact, as returned by `GET /emergency-contacts` (an array
/// of these) and by `POST` / `PUT /emergency-contacts`.
class EmergencyContactModel {
  const EmergencyContactModel({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    required this.sendOption,
    required this.channels,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.emailVerifiedAt,
    this.phoneVerifiedAt,
    this.notifySms = false,
    this.notifyEmail = false,
    this.notifyWhatsapp = false,
    this.createdAt,
    this.updatedAt,
    this.verificationSentEmail = false,
    this.verificationSentPhone = false,
  });

  final int id;
  final String name;
  final String? email;

  /// International form, e.g. `+17805550199`.
  final String? phone;

  /// `sms`, `email`, `whatsapp`, `both`, `sms_whatsapp`, `email_whatsapp`
  /// or `all`; see [channels].
  final String sendOption;

  /// Whether the contact has opened the confirmation link for that channel.
  /// An alert only uses a confirmed channel.
  final bool emailVerified;
  final bool phoneVerified;
  final DateTime? emailVerifiedAt;
  final DateTime? phoneVerifiedAt;

  /// Older per-channel flags, still sent by the API.
  final bool notifySms;
  final bool notifyEmail;
  final bool notifyWhatsapp;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// From `verification_sent` (only in the `POST` / `PUT` answer): which
  /// confirmations went out with this save.
  final bool verificationSentEmail;
  final bool verificationSentPhone;

  /// Channels this contact is alerted on: `sms`, `email`, `whatsapp`.
  /// The server's `channels` list; worked out from [sendOption] only when a
  /// response has none.
  final List<String> channels;

  bool get usesEmail => channels.contains('email');
  bool get usesSms => channels.contains('sms');
  bool get usesWhatsapp => channels.contains('whatsapp');

  /// SMS and WhatsApp both go to the phone number.
  bool get usesPhone => usesSms || usesWhatsapp;

  /// Addresses the contact has not confirmed yet: `email` / `phone` (the
  /// `channel` values of `POST /emergency-contacts/{id}/verification`).
  List<String> get pendingChannels => [
    if (usesEmail && !emailVerified) 'email',
    if (usesPhone && !phoneVerified) 'phone',
  ];

  static List<String> channelsForSendOption(String sendOption) {
    switch (sendOption) {
      case 'sms':
        return const ['sms'];
      case 'whatsapp':
        return const ['whatsapp'];
      case 'both':
        return const ['sms', 'email'];
      case 'sms_whatsapp':
        return const ['sms', 'whatsapp'];
      case 'email_whatsapp':
        return const ['email', 'whatsapp'];
      case 'all':
        return const ['sms', 'email', 'whatsapp'];
      default:
        return const ['email'];
    }
  }

  bool get isWaitingForConfirmation => pendingChannels.isNotEmpty;

  factory EmergencyContactModel.fromJson(Map<String, dynamic> json) {
    final sendOption = json['send_option']?.toString() ?? 'email';
    final rawChannels = json['channels'];
    final sent = json['verification_sent'];
    final sentMap = sent is Map ? sent : const {};
    return EmergencyContactModel(
      verificationSentEmail: sentMap['email'] == true,
      verificationSentPhone: sentMap['phone'] == true,
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: _nonEmpty(json['email']),
      phone: _nonEmpty(json['phone']),
      sendOption: sendOption,
      channels: rawChannels is List && rawChannels.isNotEmpty
          ? rawChannels.map((e) => e.toString()).toList()
          : channelsForSendOption(sendOption),
      emailVerified: json['email_verified'] == true,
      phoneVerified: json['phone_verified'] == true,
      emailVerifiedAt: _date(json['email_verified_at']),
      phoneVerifiedAt: _date(json['phone_verified_at']),
      notifySms: json['notify_sms'] == true,
      notifyEmail: json['notify_email'] == true,
      notifyWhatsapp: json['notify_whatsapp'] == true,
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
    );
  }
}

String? _nonEmpty(dynamic value) {
  final text = value?.toString().trim();
  return (text == null || text.isEmpty) ? null : text;
}

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString());
