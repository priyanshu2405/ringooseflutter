import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Themes/app_color.dart';

/// Bottom navigation row: optional "Back" on the left, a primary action
/// ("Next" / "Skip") on the right.
class OnboardingNavBar extends StatelessWidget {
  const OnboardingNavBar({
    super.key,
    required this.actionLabel,
    required this.onAction,
    this.onBack,
  });

  final String actionLabel;
  final VoidCallback onAction;

  /// Hidden when null (first page).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: Row(
        children: [
          if (onBack != null) _NavButton(label: 'Back', onPressed: onBack!),
          const Spacer(),
          _NavButton(label: actionLabel, onPressed: onAction),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: AppColor.white),
      child: Text(
        label,
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400),
      ),
    );
  }
}
