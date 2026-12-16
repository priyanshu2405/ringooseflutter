import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/plans_response.dart';
import '../Data/models/user_model.dart';
import '../Utils/hive_service.dart';

/// API calls for plans, the free trial and paid subscriptions.
class SubscriptionService {
  const SubscriptionService._();

  /// `GET /plans` (public): the plans for the carousel, plus the free trial
  /// details. Returns null data with the failed [ApiResponse] on error.
  static Future<(PlansResponse?, ApiResponse)> fetchPlans() async {
    final response = await ApiFun.get(ApiConstants.plans);
    final data = response.data;
    if (response.isSuccess && data is Map<String, dynamic>) {
      final plans = PlansResponse.fromJson(data);
      final limits = plans.paidLimits;
      if (limits != null && limits.channelsKnown) {
        await HiveService.setWhatsappOffered(limits.whatsappOffered);
      }
      return (plans, response);
    }
    return (null, response);
  }

  /// `GET /subscription`: the user's current plan (type, plan, renewal,
  /// expiry, emails/SMS remaining), answered as `{ "subscription": {...} }`.
  /// The subscription is null when the call fails.
  static Future<(UserSubscription?, ApiResponse)> fetchSubscription() async {
    final response = await ApiFun.get(ApiConstants.subscription);
    final data = response.data;
    final raw = data is Map ? data['subscription'] : null;
    if (response.isSuccess && raw is Map<String, dynamic>) {
      final subscription = UserSubscription.fromJson(raw);
      // A trial lists only email, so this can only turn the flag on.
      if (subscription.hasWhatsApp) await HiveService.setWhatsappOffered(true);
      return (subscription, response);
    }
    return (null, response);
  }

  /// `POST /subscription/cancel`: stops renewal; the plan works until
  /// `expires_at`. 409 `no_subscription` when there is nothing to cancel.
  static Future<ApiResponse> cancelSubscription() {
    return ApiFun.post(ApiConstants.subscriptionCancel);
  }

  /// `POST /subscription/checkout/square`: buys [planSlug] with the one-time
  /// [sourceId] from Square's card form. The server keeps the card (when
  /// [autoRenew]), charges one period and switches the plan on in the same
  /// answer: `200 { message: "Payment successful!", subscription }`.
  ///
  /// Reuse the same [idempotencyKey] when retrying one purchase so the
  /// customer is never charged twice. Errors: 402 `payment_declined` (the
  /// message says why), 422 `plan_not_found`, 502 `payment_provider_error`,
  /// 503 `payments_unavailable`.
  static Future<(UserSubscription?, ApiResponse)> checkoutSquare({
    required String planSlug,
    required String sourceId,
    required String idempotencyKey,
    required bool autoRenew,
    String? verificationToken,
  }) async {
    final response =
        await ApiFun.post(ApiConstants.subscriptionCheckoutSquare, {
          'plan': planSlug,
          'source_id': sourceId,
          'idempotency_key': idempotencyKey,
          'auto_renew': autoRenew,
          'verification_token': ?verificationToken,
        });
    return (_subscriptionFrom(response), response);
  }

  /// `POST /subscription/auto-renew` `{ "enabled": ... }`. Turning it off
  /// keeps the plan working until `expires_at`; turning it on needs a card
  /// on file (409 `no_card_on_file`).
  static Future<ApiResponse> setAutoRenew({required bool enabled}) {
    return ApiFun.post(ApiConstants.subscriptionAutoRenew, {
      'enabled': enabled,
    });
  }

  static UserSubscription? _subscriptionFrom(ApiResponse response) {
    final data = response.data;
    final raw = data is Map ? data['subscription'] : null;
    if (response.isSuccess && raw is Map<String, dynamic>) {
      return UserSubscription.fromJson(raw);
    }
    return null;
  }

  /// `POST /subscription/trial`: starts the free trial. 201 = started,
  /// 200 = already on a trial. 409 `trial_already_used` (this email, phone
  /// or device had one) or 409 `already_subscribed`; both carry `plans`.
  static Future<ApiResponse> startTrial() {
    return ApiFun.post(ApiConstants.subscriptionTrial);
  }
}
