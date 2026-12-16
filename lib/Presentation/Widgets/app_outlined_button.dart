import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// Full-width pill-shaped outlined button. Text and border colors default to
/// the theme's primary color when not given.
class AppOutlinedButton extends StatelessWidget {
  const AppOutlinedButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.textColor,
    this.borderColor,
  });

  final String text;
  final VoidCallback? onPressed;
  final Color? textColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: 0.5.h, horizontal: 5.5.w),
        foregroundColor: textColor ?? primary,
        // minimumSize: Size.fromHeight(6.5.h),
        shape: const StadiumBorder(),
        side: BorderSide(color: borderColor ?? primary, width: 1.5),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: 15),
      ),
      child: Text(text),
    );
  }
}
