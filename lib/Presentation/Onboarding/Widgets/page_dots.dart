import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Themes/app_color.dart';

/// Row of page indicator dots; the active dot is solid white.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.currentIndex});

  final int count;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final dotSize = 2.w;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: EdgeInsets.symmetric(horizontal: 0.8.w),
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == currentIndex
                  ? AppColor.white
                  : AppColor.white.withValues(alpha: 0.5),
            ),
          ),
      ],
    );
  }
}
