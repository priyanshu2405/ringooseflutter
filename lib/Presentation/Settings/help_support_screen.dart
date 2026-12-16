import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';

/// Settings → Help & Support: the customer service and tech support email
/// addresses. Tapping one opens the phone's email app.
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  static const String techSupportEmail = 'Tech_support@ringaroos.com';
  static const String customerServiceEmail = 'Customer_service@ringaroos.com';

  /// Opens the email app with a new message to [email]. With no email app,
  /// copies the address instead so it isn't lost.
  Future<void> _openEmail(BuildContext context, String email) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'mailto', path: email));
    } catch (_) {
      opened = false;
    }
    if (opened) return;

    await Clipboard.setData(ClipboardData(text: email));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('No email app found. $email was copied.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  icon: Icon(
                    Icons.arrow_back_ios_new,
                    color: textColor,
                    size: 5.w,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              SizedBox(height: 1.5.h),
              Text(
                'Help & Support',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColor.primary,
                ),
              ),
              SizedBox(height: 1.5.h),
              Text(
                'For customer service and tech support, email us. Tap an '
                'address to open your email app.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  height: 1.4,
                  color: subtextColor,
                ),
              ),
              SizedBox(height: 3.h),
              _EmailTile(
                icon: Icons.build_outlined,
                title: 'Tech Support',
                email: techSupportEmail,
                isDarkMode: isDarkMode,
                onTap: () => _openEmail(context, techSupportEmail),
              ),
              SizedBox(height: 1.5.h),
              _EmailTile(
                icon: Icons.support_agent_outlined,
                title: 'Customer Service',
                email: customerServiceEmail,
                isDarkMode: isDarkMode,
                onTap: () => _openEmail(context, customerServiceEmail),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One support address: icon, title, email and an "open" arrow.
class _EmailTile extends StatelessWidget {
  const _EmailTile({
    required this.icon,
    required this.title,
    required this.email,
    required this.isDarkMode,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String email;
  final bool isDarkMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final borderColor = isDarkMode ? AppColor.darkBorder : AppColor.lightBorder;
    final radius = BorderRadius.circular(14);

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? AppColor.darkSurface : AppColor.white,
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
            vertical: 0.6.h,
          ),
          leading: Icon(icon, color: AppColor.primary, size: 6.w),
          title: Text(
            title,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          subtitle: Text(
            email,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: AppColor.primary,
            ),
          ),
          trailing: Icon(Icons.mail_outline, color: textColor, size: 5.5.w),
          onTap: onTap,
        ),
      ),
    );
  }
}
