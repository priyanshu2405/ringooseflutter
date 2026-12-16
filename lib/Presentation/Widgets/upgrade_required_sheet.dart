import 'package:flutter/material.dart';

import '../Settings/subscription_plan_screen.dart';
import 'app_bottom_sheet.dart';

/// The "You need to upgrade your plan" pop-up, shown for any 403
/// `upgrade_required`. Continue opens the plan screen; Cancel closes it.
class UpgradeRequiredSheet {
  const UpgradeRequiredSheet._();

  /// [replaceCurrentScreen]: Continue replaces the screen underneath with the
  /// plan screen instead of opening it on top. [onCancel] runs after Cancel.
  static Future<void> show(
    BuildContext context, {
    required String message,
    bool isDarkMode = false,
    bool replaceCurrentScreen = false,
    VoidCallback? onCancel,
  }) {
    final navigator = Navigator.of(context);
    return AppBottomSheet.show(
      context: context,
      title: 'Upgrade Required',
      subtitle: message.isEmpty
          ? 'You need to upgrade your plan to use this option.'
          : message,
      secondaryButtonText: 'Cancel',
      primaryButtonText: 'Continue',
      isDarkMode: isDarkMode,
      onSecondaryPressed: () {
        navigator.pop(); // Close the sheet
        onCancel?.call();
      },
      onPrimaryPressed: () {
        navigator.pop(); // Close the sheet
        final route = MaterialPageRoute<void>(
          builder: (_) => SubscriptionPlanScreen(isDarkMode: isDarkMode),
        );
        if (replaceCurrentScreen) {
          navigator.pushReplacement(route);
        } else {
          navigator.push(route);
        }
      },
    );
  }
}
