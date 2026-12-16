import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// Full-width pill-shaped filled button. Colors default to the theme's
/// primary / onPrimary when not given.
class AppElevatedButton extends StatelessWidget {
  const AppElevatedButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.backgroundColor,
    this.textColor,
  });

  final String text;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,

      style: ElevatedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: 0.5.h, horizontal: 5.5.w),
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        // minimumSize: Size.fromHeight(6.h),
        shape: const StadiumBorder(),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: 15),
      ),
      child: Text(text),
    );
  }
}
