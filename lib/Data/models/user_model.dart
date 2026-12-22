import 'plans_response.dart';

/// The signed-in account, as returned in `user` by `PATCH /me`, `/login` and
/// `/register`, and as the body of `GET /me`.
///
/// Every field is optional in parsing so a missing or new key never breaks
/// the app. `GET /me` also adds [subscription] and [verification].
class UserModel {
  const UserModel({
    required this.id,
    this.name,
    this.firstName,
    this.lastName,
    this.email,
    this.emailVerifiedAt,
    this.phone,
    this.phoneVerifiedAt,
    this.whatsappNumber,
    this.whatsappVerifiedAt,
    this.sosMessage,
    this.fakeCallerName,
    this.theme,
    this.captureMode,
    this.ringtone,
    this.kind,
    this.shareLiveLocation = false,
    this.deviceUdid,
    this.country,
    this.gender,
    this.timezone,
    this.dateOfBirth,
    this.age,
    this.isMinor = false,
    this.verificationRequired = false,
    this.guardianConsentAt,
    this.termsAcceptedAt,
    this.contactNoticeAcceptedAt,
    this.subscriptionStatus,
    this.trialEndsAt,
    this.trialEmailsSent = 0,
    this.subscriptionExpiresAt,
    this.subscriptionPlanId,
    this.subscriptionCancelAtPeriodEnd = false,
    this.renewalAttempts = 0,
    this.isApiClient = false,
    this.createdAt,
    this.updatedAt,
    this.subscription,
    this.verification,
  });

  final int id;
  final String? name;
  final String? firstName;
  final String? lastName;
  final String? email;
  final DateTime? emailVerifiedAt;
  final String? phone;
  final DateTime? phoneVerifiedAt;
  final String? whatsappNumber;
  final DateTime? whatsappVerifiedAt;

  /// The custom emergency message (up to 160 characters).
  final String? sosMessage;

  /// The name shown on the fake call (up to 60 characters).
  final String? fakeCallerName;

  /// `day` or `night`.
  final String? theme;

  /// `photo` or `video`.
  final String? captureMode;

  /// The fake call's ringtone id (`classic`, `digital`, …); null = default.
  final String? ringtone;

  /// The Home mode the user last used: `call`, `alarm` or `event`.
  final String? kind;

  /// Account default for sharing live location when an alert is sent.
  final bool shareLiveLocation;
  final String? deviceUdid;

  /// Two-letter country code, e.g. `CA`.
  final String? country;
  final String? gender;

  /// IANA time zone, e.g. `America/Edmonton`.
  final String? timezone;
  final DateTime? dateOfBirth;
  final int? age;
  final bool isMinor;
  final bool verificationRequired;
  final DateTime? guardianConsentAt;
  final DateTime? termsAcceptedAt;

  /// When the user accepted the emergency contacts notice; null if not yet.
  final DateTime? contactNoticeAcceptedAt;

  /// `trial`, `paid` or `expired`.
  final String? subscriptionStatus;
  final DateTime? trialEndsAt;
  final int trialEmailsSent;
  final DateTime? subscriptionExpiresAt;
  final int? subscriptionPlanId;
  final bool subscriptionCancelAtPeriodEnd;

  /// Failed automatic renewals in a row (0 = none). The server retries once a
  /// day; saving a new card (`POST /payment-methods`) resets it, and after 3
  /// it turns renewal off.
  final int renewalAttempts;

  /// The last renewal charge failed and the plan still renews: the user
  /// should update their card.
  bool get renewalFailed =>
      renewalAttempts > 0 && (subscription?.renewsAutomatically ?? true);

  /// True for an admin-generated API key used for testing.
  final bool isApiClient;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Only in `GET /me`.
  final UserSubscription? subscription;

  /// In `GET /me`, `/login` and `/register`.
  final UserVerification? verification;

  bool get isDarkTheme => theme == 'night';
  bool get capturesVideo => captureMode == 'video';

  /// True when the user's email/phone verification is required and not complete.
  bool get needsVerification {
    if (verification != null) {
      if (verification!.isComplete) return false;
      if (verification!.required || verificationRequired) return true;
      return false;
    }
    return verificationRequired;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawSubscription = json['subscription'];
    final rawVerification = json['verification'];
    return UserModel(
      id: _int(json['id']) ?? 0,
      name: _string(json['name']),
      firstName: _string(json['first_name']),
      lastName: _string(json['last_name']),
      email: _string(json['email']),
      emailVerifiedAt: _date(json['email_verified_at']),
      phone: _string(json['phone']),
      phoneVerifiedAt: _date(json['phone_verified_at']),
      whatsappNumber: _string(json['whatsapp_number']),
      whatsappVerifiedAt: _date(json['whatsapp_verified_at']),
      sosMessage: _string(json['sos_message']),
      fakeCallerName: _string(json['fake_caller_name']),
      theme: _string(json['theme']),
      captureMode: _string(json['capture_mode']),
      ringtone: _string(json['ringtone']),
      kind: _string(json['kind']),
      shareLiveLocation: json['share_live_location'] == true,
      deviceUdid: _string(json['device_udid']),
      country: _string(json['country']),
      gender: _string(json['gender']),
      timezone: _string(json['timezone']),
      dateOfBirth: _date(json['date_of_birth']),
      age: _int(json['age']),
      isMinor: json['is_minor'] == true,
      verificationRequired: json['verification_required'] == true,
      guardianConsentAt: _date(json['guardian_consent_at']),
      termsAcceptedAt: _date(json['terms_accepted_at']),
      contactNoticeAcceptedAt: _date(json['contact_notice_accepted_at']),
      subscriptionStatus: _string(json['subscription_status']),
      trialEndsAt: _date(json['trial_ends_at']),
      trialEmailsSent: _int(json['trial_emails_sent']) ?? 0,
      subscriptionExpiresAt: _date(json['subscription_expires_at']),
      subscriptionPlanId: _int(json['subscription_plan_id']),
      subscriptionCancelAtPeriodEnd:
          json['subscription_cancel_at_period_end'] == true,
      renewalAttempts: _int(json['renewal_attempts']) ?? 0,
      isApiClient: json['is_api_client'] == true,
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
      subscription: rawSubscription is Map<String, dynamic>
          ? UserSubscription.fromJson(rawSubscription)
          : null,
      verification: rawVerification is Map<String, dynamic>
          ? UserVerification.fromJson(rawVerification)
          : null,
    );
  }
}

/// `subscription` in `GET /me` (same shape as `GET /subscription`), e.g.
/// `{ "type": "paid", "label": "Paid", "plan": null, "auto_renews": null,
/// "channels": ["sms", "email", "whatsapp"], "emails_remaining": null, ... }`.
///
/// [type] is the user's plan state (the backend keeps the top-level
/// `subscription_status` equal to it).
class UserSubscription {
  const UserSubscription({
    this.type,
    this.label,
    this.plan,
    this.autoRenews,
    this.trialEndsAt,
    this.expiresAt,
    this.channels = const [],
    this.emailsRemaining,
    this.smsRemaining,
    this.emailLimit,
    this.smsLimit,
    this.whatsappRemaining,
    this.whatsappLimit,
    this.limitsResetAt,
    this.trial,
    this.renewal,
  });

  /// `trial`, `paid` or `expired`.
  final String? type;

  /// Display text, e.g. "Paid".
  final String? label;

  /// The paid plan, or null (always null on a trial or an API key).
  final PlanModel? plan;

  /// True only when the plan will charge the card again by itself; false for
  /// a granted, expired or cancelled plan (`POST /subscription/cancel`).
  /// Kept nullable in case an older answer leaves it out.
  final bool? autoRenews;
  final DateTime? trialEndsAt;
  final DateTime? expiresAt;

  /// What the user may send on: `email`, `sms`, `whatsapp`.
  final List<String> channels;

  /// Left this month (the trial's total on a trial); null means no limit.
  /// [emailLimit] is the monthly cap (the trial's total on a trial).
  final int? emailsRemaining;
  final int? smsRemaining;
  final int? emailLimit;

  /// Monthly SMS cap on a paid plan (null = unlimited).
  final int? smsLimit;

  /// WhatsApp left this month and the monthly cap, like SMS (null = no
  /// limit). Only meaningful when [hasWhatsApp].
  final int? whatsappRemaining;
  final int? whatsappLimit;

  /// WhatsApp is switched on and the plan includes it.
  bool get hasWhatsApp => channels.contains('whatsapp');

  /// When the monthly counters start again (null when nothing is capped).
  final DateTime? limitsResetAt;

  /// Whether the free trial is running, was used, or can still be started
  /// (`subscription.trial` in `GET /subscription`).
  final TrialStatus? trial;

  /// The next automatic charge; null when the plan will not renew.
  final SubscriptionRenewal? renewal;

  /// Renewal is on (`auto_renews: true`): the only case that shows
  /// "Cancel Subscription".
  bool get renewsAutomatically => autoRenews == true;

  /// The server's rule for buying a plan (else 409 `already_subscribed`): a
  /// paid plan can be bought again only when it does not renew and has 3
  /// days or less left (the new time is added to its end).
  bool get canBuyPlan {
    if (!isPaid) return true;
    if (renewsAutomatically) return false;
    final ends = expiresAt;
    return ends != null &&
        ends.difference(DateTime.now()) <= const Duration(days: 3);
  }

  bool get isTrial => type == 'trial';
  bool get isPaid => type == 'paid';
  bool get isExpired => type == 'expired';

  factory UserSubscription.fromJson(Map<String, dynamic> json) {
    final rawChannels = json['channels'];
    final rawPlan = json['plan'];
    return UserSubscription(
      type: _string(json['type']),
      label: _string(json['label']),
      plan: rawPlan is Map<String, dynamic>
          ? PlanModel.fromJson(rawPlan)
          : null,
      autoRenews: json['auto_renews'] is bool ? json['auto_renews'] : null,
      trialEndsAt: _date(json['trial_ends_at']),
      expiresAt: _date(json['expires_at']),
      channels: rawChannels is List
          ? rawChannels.map((e) => e.toString()).toList()
          : const [],
      emailsRemaining: _int(json['emails_remaining']),
      smsRemaining: _int(json['sms_remaining']),
      emailLimit: _int(json['email_limit']),
      smsLimit: _int(json['sms_limit']),
      whatsappRemaining: _int(json['whatsapp_remaining']),
      whatsappLimit: _int(json['whatsapp_limit']),
      limitsResetAt: _date(json['limits_reset_at']),
      trial: json['trial'] is Map<String, dynamic>
          ? TrialStatus.fromJson(json['trial'])
          : null,
      renewal: json['renewal'] is Map<String, dynamic>
          ? SubscriptionRenewal.fromJson(json['renewal'])
          : null,
    );
  }
}

/// `subscription.renewal`: `{ next_charge_at, amount, currency,
/// card: { brand, last4 } }`.
class SubscriptionRenewal {
  const SubscriptionRenewal({
    this.nextChargeAt,
    this.amount,
    this.currency,
    this.cardBrand,
    this.cardLast4,
  });

  final DateTime? nextChargeAt;
  final double? amount;
  final String? currency;
  final String? cardBrand;
  final String? cardLast4;

  /// e.g. "$5.99 USD" (the currency the card is charged in).
  String? get formattedAmount => amount == null
      ? null
      : '\$${amount!.toStringAsFixed(2)}${currency == null ? '' : ' $currency'}';

  factory SubscriptionRenewal.fromJson(Map<String, dynamic> json) {
    final card = json['card'];
    final rawAmount = json['amount'];
    return SubscriptionRenewal(
      nextChargeAt: _date(json['next_charge_at']),
      amount: rawAmount is num
          ? rawAmount.toDouble()
          : double.tryParse('${rawAmount ?? ''}'),
      currency: _string(json['currency']),
      cardBrand: card is Map ? _string(card['brand']) : null,
      cardLast4: card is Map ? _string(card['last4']) : null,
    );
  }
}

/// `subscription.trial`: `{ "active": ..., "used": ..., "can_start": ... }`.
/// Show the free-trial card only while [active] or when [canStart]; hide it
/// once [used] and not [active] (the trial has ended).
class TrialStatus {
  const TrialStatus({
    this.active = false,
    this.used = false,
    this.canStart = false,
  });

  final bool active;
  final bool used;
  final bool canStart;

  factory TrialStatus.fromJson(Map<String, dynamic> json) {
    return TrialStatus(
      active: json['active'] == true,
      used: json['used'] == true,
      canStart: json['can_start'] == true,
    );
  }
}

/// `verification` in `GET /me`, `/login` and `/register`.
class UserVerification {
  const UserVerification({
    this.required = false,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.complete = false,
  });

  final bool required;
  final bool emailVerified;
  final bool phoneVerified;

  /// Until true, contacts, calls and alerts answer 403 verification_required.
  final bool complete;

  /// True when verification is completed.
  bool get isComplete => complete || (emailVerified && phoneVerified);

  factory UserVerification.fromJson(Map<String, dynamic> json) {
    return UserVerification(
      required: json['required'] == true,
      emailVerified: json['email_verified'] == true,
      phoneVerified: json['phone_verified'] == true,
      complete: json['complete'] == true,
    );
  }
}

String? _string(dynamic value) => value?.toString();

int? _int(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('${value ?? ''}');

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString());
