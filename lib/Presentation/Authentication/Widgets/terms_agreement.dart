import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Constants/app_urls.dart';
import '../../WebView/web_view_screen.dart';

/// Checkbox with "By signing up, you agree to ... Terms Of Use | Privacy
/// Policy"; the links open in the in-app web view.
///
/// It is a [FormField], so the surrounding Form validates it with the other
/// fields and shows an error below it until it is checked.
class TermsAgreement extends StatelessWidget {
  const TermsAgreement({super.key, this.onChanged});

  final ValueChanged<bool>? onChanged;

  static const String errorText =
      'Please accept the Terms Of Use and '
      'Privacy Policy';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(fontSize: 14.5);
    final linkStyle = style?.copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );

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
                  child: Wrap(
                    children: [
                      Text(
                        'By signing up, you agree to © Ringaroos Inc. ',
                        style: style,
                      ),
                      _Link(
                        label: 'Terms Of Use',
                        url: AppUrls.termsOfUse,
                        style: linkStyle,
                      ),
                      Text(' | ', style: linkStyle),
                      _Link(
                        label: 'Privacy Policy',
                        url: AppUrls.privacyPolicy,
                        style: linkStyle,
                      ),
                    ],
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

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.url, required this.style});

  final String label;
  final String url;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => WebViewScreen.open(context, label, url),
      child: Text(label, style: style),
    );
  }
}
