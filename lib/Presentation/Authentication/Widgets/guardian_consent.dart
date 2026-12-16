import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// Checkbox shown on sign-up when the "Under 18" age group is chosen; it must
/// be checked to create the account (`guardian_consent: true`).
///
/// It is a [FormField], so the surrounding Form validates it with the other
/// fields and shows an error below it until it is checked.
class GuardianConsent extends StatelessWidget {
  const GuardianConsent({super.key, this.onChanged});

  final ValueChanged<bool>? onChanged;

  static const String errorText =
      "A parent or guardian's consent is required for users under 18";

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(fontSize: 14.5);

    return FormField<bool>(
      initialValue: false,
      validator: (value) => value == true ? null : errorText,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: field.value ?? false,
                onChanged: (value) {
                  field.didChange(value ?? false);
                  onChanged?.call(value ?? false);
                },
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 1.2.h),
                  child: Text(
                    'I confirm that my parent or guardian has agreed to me '
                    'using Ringaroos.',
                    style: style,
                  ),
                ),
              ),
            ],
          ),
          if (field.hasError)
            Padding(
              padding: EdgeInsets.only(left: 3.5.w),
              child: Text(
                field.errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
