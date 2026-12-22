import 'package:app_flutter_ringaroos/Presentation/Settings/paid_plan_screen.dart';
import 'dart:io';

import 'package:app_flutter_ringaroos/Services/device_settings.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_settings_tile.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Authentication/login_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Services/auth_service.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Presentation/Add contacts/add_contacts_list_screen.dart';

import 'package:app_flutter_ringaroos/Presentation/Settings/fake_caller_name_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/custom_message_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/change_password_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Take a Tour/take_tour_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/subscription_plan_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/current_plan_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/delete_account_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/help_support_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/choose_ringtone_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/fake_event_names_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/live_location_settings_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/WebView/web_view_screen.dart';
import 'package:app_flutter_ringaroos/Constants/app_urls.dart';

class SettingsScreen extends StatelessWidget {
  final bool isDarkMode;

  const SettingsScreen({super.key, this.isDarkMode = false});

  void _showLogoutDialog(BuildContext context) {
    AppBottomSheet.show(
      context: context,
      title: 'Log Out',
      subtitle: 'Are you sure you want to log out?',
      secondaryButtonText: 'Cancel',
      primaryButtonText: 'Log Out',
      isDarkMode: isDarkMode,
      onPrimaryPressed: () {
        Navigator.pop(context); // Close bottom sheet
        _logout(context);
      },
    );
  }

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    // Blocking loader while the server call runs.
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black26,
      builder: (_) => PopScope(canPop: false, child: showSimpleLoaderOverlay()),
    );

    final response = await AuthService.logoutAndClear();

    // A 401 is already handled by ApiFun, which has replaced every screen
    // (this loader included) with the auth screen.
    if (response.statusCode == 401 ||
        response.code == ApiErrorCodes.unauthenticated) {
      return;
    }

    if (!response.isSuccess) {
      navigator.pop(); // Close the loader
      // No internet is already shown as a snackbar by ApiFun.
      if (response.code == ApiErrorCodes.noInternet) return;
      if (!context.mounted) return;
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message,
        primaryButtonText: 'Ok',
        isDarkMode: isDarkMode,
      );
      return;
    }

    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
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
              // Header back button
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

              // Title: Settings
              Text(
                'Settings',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColor.primary,
                ),
              ),

              SizedBox(height: 1.5.h),

              // Description Text
              Text(
                'Wifi or active data service is required for this app, Active data service and appropriate data charges will also apply.',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: subtextColor,
                  height: 1.4,
                ),
              ),

              SizedBox(height: 3.h),

              // Tiles List
              AppSettingsTile(
                icon: Icons.person_add_outlined,
                title: 'Add Contacts',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AddContactsListScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.person_outline,
                title: "Fake Caller's Name",
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          FakeCallerNameScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.mail_outline,
                title: 'Custom Message',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          CustomMessageScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.lock_outline,
                title: 'Change Password',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ChangePasswordScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              if (Platform.isAndroid) _FullScreenTile(isDarkMode: isDarkMode),
              AppSettingsTile(
                icon: Icons.event_note_outlined,
                title: 'Alarm & Event Names',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          FakeEventNamesScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.music_note_outlined,
                title: 'Choose Ringtone',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ChooseRingtoneScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.location_on_outlined,
                title: 'Live Location',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LiveLocationSettingsScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.info_outline,
                title: 'Take a Tour',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TakeTourScreen(),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.support_agent_outlined,
                title: 'Help & Support',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HelpSupportScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.assignment_outlined,
                title: 'Subscription plan',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          SubscriptionPlanScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.monetization_on_outlined,
                title: 'Subscribe Now',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaidPlanScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),
              AppSettingsTile(
                icon: Icons.sell_outlined,
                title: 'Current Plan',
                isDarkMode: isDarkMode,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CurrentPlanScreen(isDarkMode: isDarkMode),
                    ),
                  );
                },
              ),

              SizedBox(height: 4.h),

              // Log Out Button
              Center(
                child: GestureDetector(
                  onTap: () => _showLogoutDialog(context),
                  child: Text(
                    'Log Out',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColor.primary,
                    ),
                  ),
                ),
              ),

              SizedBox(height: 1.5.h),

              // Delete Account (required by the Play Store)
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DeleteAccountScreen(isDarkMode: isDarkMode),
                    ),
                  ),
                  child: Text(
                    'Delete Account',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: subtextColor,
                      decoration: TextDecoration.underline,
                      decorationColor: subtextColor,
                    ),
                  ),
                ),
              ),

              SizedBox(height: 1.h),

              // Copyright
              Center(
                child: Text(
                  '© Ringaroos Inc.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: subtextColor,
                  ),
                ),
              ),

              SizedBox(height: 0.5.h),

              // Terms & Privacy (addresses from GET /links)
              Builder(
                builder: (context) {
                  final linkStyle = TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColor.primary,
                  );
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => WebViewScreen.open(
                          context,
                          'Terms of use',
                          AppUrls.termsOfUse,
                        ),
                        child: Text('Terms of use', style: linkStyle),
                      ),
                      Text(' | ', style: linkStyle),
                      GestureDetector(
                        onTap: () => WebViewScreen.open(
                          context,
                          'Privacy Policy',
                          AppUrls.privacyPolicy,
                        ),
                        child: Text('Privacy Policy', style: linkStyle),
                      ),
                    ],
                  );
                },
              ),

              SizedBox(height: 3.h),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings → "Show Calls Full Screen" (Android): whether "Display over other
/// apps" is on, so the fake call / alarm opens full screen and the event
/// reminder stays on screen even while the phone is in use. Tapping opens
/// the switch; the On/Off updates when the user comes back.
class _FullScreenTile extends StatefulWidget {
  const _FullScreenTile({required this.isDarkMode});

  final bool isDarkMode;

  @override
  State<_FullScreenTile> createState() => _FullScreenTileState();
}

class _FullScreenTileState extends State<_FullScreenTile> {
  bool? _on;
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: _refresh,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _refresh();
  }

  Future<void> _refresh() async {
    final on = await DeviceSettings.canDrawOverlays();
    if (mounted) setState(() => _on = on);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = _on;
    return AppSettingsTile(
      icon: Icons.fullscreen,
      title: 'Show Calls Full Screen',
      subtitle: on == false
          ? 'Off: calls and reminders are small pop-ups while the phone is '
                'in use. Tap to turn on "Display over other apps".'
          : null,
      trailingText: on == null ? null : (on ? 'On' : 'Off'),
      trailingTextColor: on == false ? AppColor.primary : null,
      isDarkMode: widget.isDarkMode,
      onTap: DeviceSettings.openOverlaySettings,
    );
  }
}
