import 'dart:math';

import 'package:flutter/foundation.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/plans_response.dart';
import 'payment_method_service.dart';
import 'square_card_service.dart';
import 'subscription_service.dart';
import 'user_service.dart';

/// How a Square payment or card update ended.
class SquareResult {
  const SquareResult({
    required this.success,
    this.cancelled = false,
    this.cardNotSaved = false,
    this.message = '',
  });

  const SquareResult.cancelled() : this(success: false, cancelled: true);

  final bool success;

  /// The plan was paid with auto-renew on, but Square would not keep the
  /// card (`card_saved: false`), so it won't renew: offer to add a card.
  final bool cardNotSaved;

  /// The user closed Square's card form; show nothing.
  final bool cancelled;
  final String message;
}

/// Buying a plan and updating the saved card with Square (guide: "Payments:
/// Square, with automatic renewal").
class SquareCheckoutService {
  const SquareCheckoutService._();

  /// Square's card form and buyer verification →
  /// `POST /subscription/checkout/square` (with `verification_token` when
  /// Square made one). The plan is on as soon as this answers 200 (no
  /// waiting for a webhook).
  ///
  /// [onCardReady] runs once the form has closed and the server is being
  /// called, so the screen can show its loader.
  static Future<SquareResult> buyPlan({
    required PaymentsConfig payments,
    required PlanModel plan,
    required bool autoRenew,
    VoidCallback? onCardReady,
  }) async {
    final SquareCard? card;
    try {
      card = await SquareCardService.collectCard(
        applicationId: payments.applicationId,
        locationId: payments.locationId,
        buyerAction: SquareCardService.actionCharge,
        amount: (plan.price * 100).round(),
        currency: payments.currency,
        buttonTitle: 'Pay ${payments.chargeFor(plan)}',
      );
    } catch (e) {
      return _formError('buyPlan', e);
    }
    if (card == null) return const SquareResult.cancelled();
    onCardReady?.call();

    // One key per card attempt; the same key on a retry of it.
    final idempotencyKey = _newIdempotencyKey();
    Future<ApiResponse> checkout() async {
      final (_, response) = await SubscriptionService.checkoutSquare(
        planSlug: plan.slug,
        sourceId: card!.nonce,
        idempotencyKey: idempotencyKey,
        autoRenew: autoRenew,
        verificationToken: card.verificationToken,
      );
      return response;
    }

    var response = await checkout();
    // No answer (connection dropped or timed out): the charge may have gone
    // through, so retry once with the same key. Square then returns the
    // first result instead of charging twice.
    if (response.statusCode == 0) response = await checkout();

    if (!response.isSuccess) {
      return SquareResult(success: false, message: _checkoutError(response));
    }
    UserService.fetchMe(); // Refresh the saved plan in the background.
    final data = response.data;
    return SquareResult(
      success: true,
      cardNotSaved: autoRenew && data is Map && data['card_saved'] == false,
      message: response.message.isEmpty
          ? 'Payment successful!'
          : response.message,
    );
  }

  /// Square's card form and buyer verification → `POST /payment-methods`:
  /// adds the card or replaces the saved one (e.g. after a failed renewal,
  /// which resets the retries).
  static Future<SquareResult> saveCard({
    required PaymentsConfig payments,
    VoidCallback? onCardReady,
  }) async {
    final SquareCard? card;
    try {
      card = await SquareCardService.collectCard(
        applicationId: payments.applicationId,
        locationId: payments.locationId,
        buyerAction: SquareCardService.actionStore,
        buttonTitle: 'Save Card',
      );
    } catch (e) {
      return _formError('saveCard', e);
    }
    if (card == null) return const SquareResult.cancelled();
    onCardReady?.call();

    final response = await PaymentMethodService.saveCard(
      card.nonce,
      verificationToken: card.verificationToken,
    );
    if (!response.isSuccess) {
      return SquareResult(success: false, message: _errorText(response));
    }
    return SquareResult(
      success: true,
      message: response.message.isEmpty
          ? 'Your card has been saved.'
          : response.message,
    );
  }

  /// The card form failed to open, or the bank's verification failed.
  static SquareResult _formError(String caller, Object error) {
    debugPrint('SquareCheckoutService.$caller: $error');
    return SquareResult(
      success: false,
      message: error is SquareCardException
          ? error.message
          : 'The card form could not be opened. Please try again.',
    );
  }

  static String _checkoutError(ApiResponse response) {
    switch (response.code) {
      case ApiErrorCodes.paymentDeclined:
        return response.message.isEmpty
            ? 'Your card was declined. Please try another card.'
            : response.message;
      case ApiErrorCodes.alreadySubscribed:
        // The screen was out of date; nothing was charged.
        return response.message.isEmpty
            ? 'You already have an active plan. You can buy a new one in the '
                  'last 3 days of your current plan.'
            : response.message;
      case ApiErrorCodes.planNotFound:
        return 'This plan is no longer available.';
      case ApiErrorCodes.paymentsUnavailable:
        return 'Card payments are not available right now. Please try again '
            'later.';
    }
    return _errorText(response);
  }

  static String _errorText(ApiResponse response) {
    if (response.code == ApiErrorCodes.noInternet) {
      return 'No internet connection. Please try again.';
    }
    if (response.statusCode >= 500 || response.message.isEmpty) {
      return 'Something went wrong!';
    }
    final field =
        response.fieldError('source_id') ?? response.fieldError('plan');
    return field ?? response.message;
  }

  /// A random 32-character hex key, unique per purchase attempt.
  static String _newIdempotencyKey() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
