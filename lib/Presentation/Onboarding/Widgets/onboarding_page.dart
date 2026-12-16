import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Themes/app_color.dart';
import '../../Widgets/app_logo.dart';
import '../onboarding_content.dart';

/// One onboarding page: logo, image, title, description and optional
/// highlights. Background and navigation live in the parent screen.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, required this.content});

  final OnboardingContent content;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 5.h),
      child: Column(
        children: [
          const AppLogo(color: AppColor.white, widthPercent: 45),
          SizedBox(height: 5.h),
          // The asset already includes the dashed ring.
          Image.asset(content.image, width: 50.w, height: 50.w),
          SizedBox(height: 4.h),
          Text(
            content.title,
            textAlign: TextAlign.center,
            style: textTheme.titleLarge?.copyWith(
              color: AppColor.white,
              fontSize: 18,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            content.description,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColor.white,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          if (content.highlights.isNotEmpty) ...[
            SizedBox(height: 2.h),
            _Highlights(items: content.highlights),
          ],
        ],
      ),
    );
  }
}

class _Highlights extends StatelessWidget {
  const _Highlights({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: AppColor.white, fontSize: 14);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8.w,
      runSpacing: 1.h,
      children: [for (final item in items) Text('•  $item', style: style)],
    );
  }
}
