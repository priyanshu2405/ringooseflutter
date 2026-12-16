import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../generated/assets.dart';

/// Ringaroos logo. Pass [color] to tint it (e.g. white on red backgrounds);
/// leave it null to show the original red logo.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.color, this.widthPercent = 50});

  final Color? color;

  /// Logo width as a percentage of the screen width.
  final double widthPercent;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      Assets.appAppLogo,
      width: widthPercent.w,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: BlendMode.srcIn,
    );
  }
}
