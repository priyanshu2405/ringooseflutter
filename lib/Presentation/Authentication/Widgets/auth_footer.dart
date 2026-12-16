import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Constants/app_urls.dart';
import '../../../Themes/app_color.dart';
import '../../WebView/web_view_screen.dart';

/// "© Ringaroos Inc." with tappable Terms of use / Privacy Policy links.
class AuthFooter extends StatelessWidget {
  const AuthFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: AppColor.white,
      fontSize: 16,
      fontWeight: FontWeight.w400,
    );

    return Column(
      children: [
        Text('© Ringaroos Inc.', style: style),
        SizedBox(height: 0.5.h),
        // Wrap (not Row) so the links drop to a second line on narrow
        // screens or with large accessibility text instead of overflowing.
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _FooterLink(
              label: 'Terms of use',
              url: AppUrls.termsOfUse,
              style: style,
            ),
            Text(' | ', style: style),
            _FooterLink(
              label: 'Privacy Policy',
              url: AppUrls.privacyPolicy,
              style: style,
            ),
          ],
        ),
      ],
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.url,
    required this.style,
  });

  final String label;
  final String url;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => WebViewScreen.open(context, label, url),
      child: Text(label, style: style),
    );
  }
}
