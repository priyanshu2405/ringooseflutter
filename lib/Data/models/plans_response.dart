/// Response of `GET /plans`: the paid plans, the free trial details and the
/// Square settings for paying.
class PlansResponse {
  const PlansResponse({
    required this.plans,
    this.trial,
    this.payments,
    this.paidLimits,
    this.currency = 'CAD',
  });

  final List<PlanModel> plans;
  final TrialModel? trial;

  /// Monthly sending limits of the paid plans.
  final PaidLimits? paidLimits;

  /// How to start Square's In-App Payments SDK.
  final PaymentsConfig? payments;

  /// ISO currency of every price, e.g. `CAD`.
  final String currency;

  factory PlansResponse.fromJson(Map<String, dynamic> json) {
    final rawPlans = json['plans'];
    final rawTrial = json['trial'];
    return PlansResponse(
      plans: rawPlans is List
          ? rawPlans
                .whereType<Map<String, dynamic>>()
                .map(PlanModel.fromJson)
                .toList()
          : const [],
      trial: rawTrial is Map<String, dynamic>
          ? TrialModel.fromJson(rawTrial)
          : null,
      payments: json['payments'] is Map<String, dynamic>
          ? PaymentsConfig.fromJson(json['payments'])
          : null,
      paidLimits: json['paid_limits'] is Map<String, dynamic>
          ? PaidLimits.fromJson(
              json['paid_limits'],
              paidChannels: json['paid_channels'],
            )
          : null,
      currency: json['currency']?.toString() ?? 'CAD',
    );
  }
}

/// `paid_limits` in `GET /plans`: `{ emails_per_month, sms_per_month,
/// whatsapp_per_month }`, null meaning unlimited; plus whether a paid plan
/// includes WhatsApp (`paid_channels`, which lists it only once WhatsApp is
/// switched on).
class PaidLimits {
  const PaidLimits({
    this.emailsPerMonth,
    this.smsPerMonth,
    this.whatsappPerMonth,
    this.whatsappOffered = false,
    this.channelsKnown = false,
  });

  final int? emailsPerMonth;
  final int? smsPerMonth;
  final int? whatsappPerMonth;

  /// A paid plan alerts contacts by WhatsApp too.
  final bool whatsappOffered;

  /// The server sent `paid_channels` (older servers don't), so
  /// [whatsappOffered] is known rather than assumed false.
  final bool channelsKnown;

  /// Plan card points, e.g. "Up to 100 emails per month".
  List<String> get features => [
    emailsPerMonth == null
        ? 'Unlimited emails'
        : 'Up to $emailsPerMonth emails per month',
    smsPerMonth == null ? 'Unlimited SMS' : 'Up to $smsPerMonth SMS per month',
    if (whatsappOffered)
      whatsappPerMonth == null
          ? 'Unlimited WhatsApp'
          : 'Up to $whatsappPerMonth WhatsApp per month',
  ];

  factory PaidLimits.fromJson(
    Map<String, dynamic> json, {
    Object? paidChannels,
  }) {
    final channels = paidChannels is List
        ? paidChannels.map((e) => e.toString()).toList()
        : null;
    return PaidLimits(
      emailsPerMonth: (json['emails_per_month'] as num?)?.toInt(),
      smsPerMonth: (json['sms_per_month'] as num?)?.toInt(),
      whatsappPerMonth: (json['whatsapp_per_month'] as num?)?.toInt(),
      whatsappOffered: channels?.contains('whatsapp') ?? false,
      channelsKnown: channels != null,
    );
  }
}

/// `payments` in `GET /plans`: the values Square's In-App Payments SDK is
/// started with.
class PaymentsConfig {
  const PaymentsConfig({
    required this.provider,
    required this.available,
    required this.applicationId,
    required this.locationId,
    required this.environment,
    required this.currency,
  });

  /// `square`.
  final String provider;

  /// False: show "payments unavailable".
  final bool available;
  final String applicationId;
  final String locationId;

  /// `sandbox` or `production`.
  final String environment;

  /// The currency the card is actually charged in (the Square location's;
  /// may differ from the plans' `currency`, e.g. USD in the sandbox).
  final String currency;

  /// Payments can be taken now.
  bool get canPay => available && applicationId.isNotEmpty;

  /// What [plan] will charge, e.g. "$5.99 USD". The number is the same in
  /// either currency.
  String chargeFor(PlanModel plan) => '${plan.formattedPrice} $currency';

  factory PaymentsConfig.fromJson(Map<String, dynamic> json) {
    return PaymentsConfig(
      provider: json['provider']?.toString() ?? '',
      available: json['available'] == true,
      applicationId: json['application_id']?.toString() ?? '',
      locationId: json['location_id']?.toString() ?? '',
      environment: json['environment']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'CAD',
    );
  }
}

class PlanModel {
  const PlanModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.price,
    required this.durationLabel,
    required this.billingInterval,
    required this.billingIntervalCount,
    required this.features,
    required this.isFeatured,
    this.currency = 'CAD',
    this.androidProductId,
    this.iosProductId,
  });

  final int id;
  final String name;

  /// Sent to `POST /subscription/checkout` as `plan`, e.g. `monthly`.
  final String slug;
  final double price;

  /// Ready-made period text, e.g. "Per Month" or "6 Months".
  final String durationLabel;

  /// `month` or `year`.
  final String billingInterval;
  final int billingIntervalCount;
  final List<String> features;
  final bool isFeatured;

  /// ISO currency of [price], e.g. `CAD`.
  final String currency;
  final String? androidProductId;
  final String? iosProductId;

  /// Price with two decimals, e.g. "$5.99" (the plan screen shows only the
  /// dollar sign; prices are in [currency]).
  String get formattedPrice => '\$${price.toStringAsFixed(2)}';

  /// How many months one payment covers: 1, 6, 12.
  int get months {
    final count = billingIntervalCount <= 0 ? 1 : billingIntervalCount;
    return billingInterval == 'year' ? 12 * count : count;
  }

  /// The plan that is billed every month.
  bool get isMonthly => months == 1;

  /// How much less than paying [monthly] for the same months, in whole
  /// percent (e.g. 18 for $34.50 against 6 × $6.99), or null when there is
  /// no saving. Shown at the top of the Six-Month and Yearly cards.
  int? savingsAgainst(PlanModel? monthly) {
    if (monthly == null || isMonthly || monthly.price <= 0) return null;
    final full = monthly.price * months;
    final percent = ((1 - price / full) * 100).round();
    return percent > 0 ? percent : null;
  }

  /// The Monthly plan among [plans], if there is one.
  static PlanModel? monthlyIn(Iterable<PlanModel> plans) {
    for (final plan in plans) {
      if (plan.isMonthly) return plan;
    }
    return null;
  }

  /// The points on this plan's card (client, Dec 2026): the Monthly plan
  /// lists its limits and features; the longer plans only say they are the
  /// same, since their saving is shown at the top.
  List<String> cardFeatures(PaidLimits? limits) => isMonthly
      ? [...?limits?.features, ...features]
      : const ['Same features as the Monthly Plan'];

  /// The renewal period for the auto-renew notice: "month", "6 months",
  /// "year".
  String get renewalPeriod {
    final unit = billingInterval.isEmpty ? 'month' : billingInterval;
    return billingIntervalCount <= 1 ? unit : '$billingIntervalCount ${unit}s';
  }

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'];
    return PlanModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      durationLabel: json['duration_label']?.toString() ?? '',
      billingInterval: json['billing_interval']?.toString() ?? '',
      billingIntervalCount:
          (json['billing_interval_count'] as num?)?.toInt() ?? 1,
      features: rawFeatures is List
          ? rawFeatures.map((e) => e.toString()).toList()
          : const [],
      isFeatured: json['is_featured'] == true,
      currency: json['currency']?.toString() ?? 'CAD',
      androidProductId: json['android_product_id']?.toString(),
      iosProductId: json['ios_product_id']?.toString(),
    );
  }
}

class TrialModel {
  const TrialModel({
    required this.days,
    required this.emailOnly,
    required this.emailLimit,
  });

  final int days;
  final bool emailOnly;
  final int emailLimit;

  factory TrialModel.fromJson(Map<String, dynamic> json) {
    return TrialModel(
      days: (json['days'] as num?)?.toInt() ?? 0,
      emailOnly: json['email_only'] == true,
      emailLimit: (json['email_limit'] as num?)?.toInt() ?? 0,
    );
  }
}
