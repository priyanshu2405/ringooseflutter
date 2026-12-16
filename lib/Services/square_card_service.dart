import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:square_in_app_payments/in_app_payments.dart';
import 'package:square_in_app_payments/models.dart';

import '../Utils/hive_service.dart';

/// A card entered in Square's form: the one-time token (sent to our server
/// as `source_id`) and, when Square verified the buyer (3-D Secure), the
/// `verification_token`.
class SquareCard {
  const SquareCard({required this.nonce, this.verificationToken});

  final String nonce;
  final String? verificationToken;
}

/// The card form closed with an error (e.g. the bank's verification failed).
class SquareCardException implements Exception {
  const SquareCardException(this.message);

  final String message;

  @override
  String toString() => 'SquareCardException: $message';
}

/// Opens Square's own card form (In-App Payments SDK). The card number is
/// typed into Square's form and goes to Square only; the app receives a
/// one-time token (the "nonce").
class SquareCardService {
  const SquareCardService._();

  /// Square's `buyerAction` values.
  static const String actionCharge = 'Charge';
  static const String actionStore = 'Store';

  /// Shows the card form, then Square's buyer verification: the bank may
  /// ask the user to confirm (3-D Secure), otherwise it passes silently.
  /// The form closes before our server is called, so errors are shown by
  /// the screen.
  ///
  /// [amount] (in cents, in [currency]) is needed for [actionCharge].
  /// [buttonTitle] is the submit button's text on iOS (e.g. "Pay $5.99");
  /// Android shows the fixed "Continue" from `sqip_card_entry.xml`.
  ///
  /// Returns null when the user cancelled; throws [SquareCardException] when
  /// verification failed.
  static Future<SquareCard?> collectCard({
    required String applicationId,
    required String locationId,
    required String buyerAction,
    int? amount,
    String? currency,
    String buttonTitle = 'Continue',
  }) async {
    final completer = Completer<SquareCard?>();
    try {
      await InAppPayments.setSquareApplicationId(applicationId);
      if (Platform.isIOS) await _applyIosTheme(buttonTitle);
      await InAppPayments.startCardEntryFlowWithBuyerVerification(
        buyerAction: buyerAction,
        money: amount == null || currency == null
            ? null
            : Money(
                (b) => b
                  ..amount = amount
                  ..currencyCode = currency,
              ),
        squareLocationId: locationId,
        contact: _buyer(),
        onBuyerVerificationSuccess: (details) {
          if (completer.isCompleted) return;
          completer.complete(
            SquareCard(
              nonce: details.nonce,
              verificationToken: details.token.isEmpty ? null : details.token,
            ),
          );
        },
        onBuyerVerificationFailure: (error) {
          debugPrint(
            'SquareCardService: verification failed: ${error.code} '
            '${error.debugCode} ${error.debugMessage}',
          );
          if (completer.isCompleted) return;
          // Square's own text is meant for developers ("Please contact the
          // developer…"), so the user gets a plain message; the details are
          // in the log above.
          completer.completeError(
            const SquareCardException(
              'Your card could not be verified. Please try again or use '
              'another card.',
            ),
          );
        },
        onCardEntryCancel: () {
          if (!completer.isCompleted) completer.complete(null);
        },
      );
    } catch (e) {
      debugPrint('SquareCardService: card form failed: $e');
      if (!completer.isCompleted) completer.completeError(e);
    }
    return completer.future;
  }

  /// The signed-in user, for the bank's verification.
  static Contact _buyer() {
    final user = HiveService.userProfile;
    final givenName = user?.firstName ?? user?.name ?? '';
    return Contact(
      (b) => b
        ..givenName = givenName.isEmpty ? 'Customer' : givenName
        ..familyName = user?.lastName
        ..email = user?.email
        ..phone = user?.phone
        ..countryCode = user?.country,
    );
  }

  /// iOS card form in the app's colours (Android: `sqip_card_entry.xml`).
  /// The app's Poppins font is bundled for Flutter only, so iOS keeps the
  /// system font here.
  static Future<void> _applyIosTheme(String buttonTitle) {
    RGBAColorBuilder color(int r, int g, int b) => RGBAColorBuilder()
      ..r = r
      ..g = g
      ..b = b
      ..a = 1.0;

    final theme = IOSThemeBuilder()
      ..saveButtonTitle = buttonTitle
      ..tintColor =
          color(0xE2, 0x28, 0x3E) // AppColor.primary
      ..errorColor = color(0xE2, 0x28, 0x3E)
      ..saveButtonTextColor = color(0xFF, 0xFF, 0xFF)
      ..backgroundColor = color(0xFF, 0xFF, 0xFF)
      ..textColor = color(0x1A, 0x1A, 0x1A)
      ..placeholderTextColor = color(0xAF, 0xAF, 0xAF)
      ..keyboardAppearance = KeyboardAppearance.light;
    return InAppPayments.setIOSCardEntryTheme(theme.build());
  }
}
