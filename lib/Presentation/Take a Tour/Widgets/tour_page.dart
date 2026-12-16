import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Themes/app_color.dart';
import '../tour_content.dart';
import 'tour_block_view.dart';
import 'tour_illustration.dart';

/// One tour page. Illustration pages show the image in a dashed circle with
/// the title below it; mockup pages show the title above a phone screenshot.
/// Background, dots and the final button live in the parent screen.
class TourPage extends StatelessWidget {
  const TourPage({super.key, required this.content});

  final TourContent content;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      color: AppColor.white,
      fontSize: 19,
      fontWeight: FontWeight.w600,
      height: 1.3,
    );
    final title = content.title.isEmpty
        ? null
        : Text(content.title, style: titleStyle, textAlign: TextAlign.center);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(5.w, 3.h, 5.w, 4.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: content.isMockup
            ? [
                if (title != null) ...[title, SizedBox(height: 3.h)],
                Center(
                  child: Image.asset(
                    content.image,
                    width: 83.w,
                    fit: BoxFit.contain,
                  ),
                ),
              ]
            : [
                Center(
                  child: TourIllustration(image: content.image, size: 48.w),
                ),
                if (title != null) ...[SizedBox(height: 3.h), title],
                SizedBox(height: 2.h),
                for (final block in content.blocks) TourBlockView(block: block),
              ],
      ),
    );
  }
}
