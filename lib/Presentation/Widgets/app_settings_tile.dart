import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';

/// Reusable settings list tile with leading icon, title, optional trailing text,
/// and trailing icon.
class AppSettingsTile extends StatelessWidget {
  const AppSettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.iconColor,
    this.trailingText,
    this.trailingTextColor,
    this.trailingIcon = Icons.chevron_right,
    this.onTap,
    this.isDarkMode = false,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final String? trailingText;
  final Color? trailingTextColor;
  final IconData? trailingIcon;
  final VoidCallback? onTap;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final borderColor = isDarkMode ? AppColor.darkBorder : AppColor.lightBorder;
    final cardColor = isDarkMode ? AppColor.darkSurface : AppColor.white;
    final radius = BorderRadius.circular(14);

    return Container(
      margin: EdgeInsets.only(bottom: 1.5.h),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: radius,
        border: Border.all(color: borderColor),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: EdgeInsets.symmetric(
            horizontal: 4.w,
            vertical: 0.05.h,
          ),
          leading: Icon(icon, color: iconColor ?? textColor, size: 5.5.w),
          title: Text(
            title,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          subtitle: (subtitle == null || subtitle!.isEmpty)
              ? null
              : Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: subtitleColor ?? textColor.withValues(alpha: 0.7),
                  ),
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailingText != null && trailingText!.isNotEmpty) ...[
                Text(
                  trailingText!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: trailingTextColor ?? AppColor.primary,
                  ),
                ),
                SizedBox(width: 2.w),
              ],
              if (trailingIcon != null)
                Icon(trailingIcon, color: textColor, size: 5.5.w),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
