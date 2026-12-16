import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/settings_screen.dart';

class HomeHeader extends StatelessWidget {
  final bool isDarkMode;
  final VoidCallback onThemeToggle;

  const HomeHeader({
    super.key,
    required this.isDarkMode,
    required this.onThemeToggle,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: onThemeToggle,
            child: Row(
              children: [
                Icon(
                  isDarkMode ? CupertinoIcons.moon : CupertinoIcons.sun_max,
                  color: textColor,
                  size: 5.w,
                ),
                SizedBox(width: 2.w),
                Text(
                  isDarkMode ? 'Night' : 'Day',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(isDarkMode: isDarkMode),
                ),
              );
            },
            child: Row(
              children: [
                Icon(CupertinoIcons.settings, color: textColor, size: 5.w),
                SizedBox(width: 2.w),
                Text(
                  'Settings',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
