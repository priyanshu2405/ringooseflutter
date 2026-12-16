import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';

class HomeActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;
  final bool isDarkMode;

  const HomeActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isPrimary
        ? AppColor.primary
        : (isDarkMode ? const Color(0xFFE0E5EC) : const Color(0xFFE2E8F0));
    final iconColor = isPrimary ? AppColor.white : AppColor.black;
    final textColor = isPrimary
        ? AppColor.primary
        : (isDarkMode ? AppColor.white : AppColor.black);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 16.w,
            height: 16.w,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: isPrimary
                  ? [
                      BoxShadow(
                        color: AppColor.primary.withValues(alpha: 0.5),
                        blurRadius: 20,
                        spreadRadius: 2,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : [],
            ),
            child: Icon(icon, size: 8.w, color: iconColor),
          ),
        ),
        SizedBox(height: 1.5.h),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
