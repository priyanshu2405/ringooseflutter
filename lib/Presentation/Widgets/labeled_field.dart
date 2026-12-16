import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// Places a label above a form field. Shared by [AppTextField],
/// [AppDropdownField] and [AppPhoneField] so spacing stays consistent.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  /// Inner padding used by every form field in the app.
  static EdgeInsets get contentPadding =>
      EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.6.h);

  /// Text size used for field input, hints and dropdown values.
  static double get inputFontSize => 15;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 3.5.w),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 15),
          ),
        ),
        SizedBox(height: 1.h),
        child,
      ],
    );
  }
}
