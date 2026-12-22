import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'app_elevated_button.dart';
import 'app_outlined_button.dart';

/// Universal Bottom Sheet matching the app design system.
///
/// Supports customizable [title], [subtitle], primary button ([primaryButtonText], [onPrimaryPressed]),
/// and optional secondary button ([secondaryButtonText], [onSecondaryPressed]).
class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.primaryButtonText = 'OK',
    this.onPrimaryPressed,
    this.secondaryButtonText,
    this.onSecondaryPressed,
    this.titleColor,
    this.isDarkMode = false,
  });

  final String title;
  final String? subtitle;
  final String primaryButtonText;
  final VoidCallback? onPrimaryPressed;
  final String? secondaryButtonText;
  final VoidCallback? onSecondaryPressed;
  final Color? titleColor;
  final bool isDarkMode;

  /// How long a success message ("Message Sent", "Contact added
  /// successfully", …) stays before it closes by itself. Errors and
  /// questions wait for a tap.
  static const Duration successShownFor = Duration(seconds: 5);

  /// Helper to display the modal bottom sheet easily.
  ///
  /// [autoCloseAfter]: the sheet closes by itself after this long, as if
  /// the primary button were tapped ([onPrimaryPressed] runs), unless it
  /// was closed before. [dismissible] false: only its buttons close it.
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    String primaryButtonText = 'OK',
    VoidCallback? onPrimaryPressed,
    String? secondaryButtonText,
    VoidCallback? onSecondaryPressed,
    Color? titleColor,
    bool isDarkMode = false,
    Duration? autoCloseAfter,
    bool dismissible = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // Not dismissible: no tap outside, drag or Back; only its buttons.
      isDismissible: dismissible,
      enableDrag: dismissible,
      builder: (context) {
        final sheet = AppBottomSheet(
          title: title,
          subtitle: subtitle,
          primaryButtonText: primaryButtonText,
          onPrimaryPressed: onPrimaryPressed,
          secondaryButtonText: secondaryButtonText,
          onSecondaryPressed: onSecondaryPressed,
          titleColor: titleColor,
          isDarkMode: isDarkMode,
        );
        if (!dismissible) return PopScope(canPop: false, child: sheet);
        if (autoCloseAfter == null) return sheet;
        return _AutoClose(
          after: autoCloseAfter,
          onClose: onPrimaryPressed,
          child: sheet,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = isDarkMode ? AppColor.darkSurface : AppColor.white;
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(6.w, 4.h, 6.w, 5.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: titleColor ?? AppColor.primary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              SizedBox(height: 1.5.h),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: subtextColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
            SizedBox(height: 3.5.h),
            if (secondaryButtonText != null && secondaryButtonText!.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: AppOutlinedButton(
                      text: secondaryButtonText!,
                      textColor: textColor,
                      borderColor: isDarkMode
                          ? AppColor.darkBorder
                          : AppColor.lightBorder,
                      onPressed: () {
                        if (onSecondaryPressed != null) {
                          onSecondaryPressed!();
                        } else {
                          Navigator.pop(context);
                        }
                      },
                    ),
                  ),
                  SizedBox(width: 3.w),
                  Expanded(
                    child: AppElevatedButton(
                      text: primaryButtonText,
                      onPressed: () {
                        if (onPrimaryPressed != null) {
                          onPrimaryPressed!();
                        } else {
                          Navigator.pop(context);
                        }
                      },
                    ),
                  ),
                ],
              )
            else
              AppElevatedButton(
                text: primaryButtonText,
                onPressed: () {
                  if (onPrimaryPressed != null) {
                    onPrimaryPressed!();
                  } else {
                    Navigator.pop(context);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Closes the sheet it wraps after [after]: runs [onClose] (the primary
/// button's action) or pops the sheet. Does nothing once the sheet is gone
/// or something else is shown on top of it.
class _AutoClose extends StatefulWidget {
  const _AutoClose({
    required this.after,
    required this.onClose,
    required this.child,
  });

  final Duration after;
  final VoidCallback? onClose;
  final Widget child;

  @override
  State<_AutoClose> createState() => _AutoCloseState();
}

class _AutoCloseState extends State<_AutoClose> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.after, _close);
  }

  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
