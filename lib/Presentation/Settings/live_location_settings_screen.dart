import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Services/live_location_service.dart';
import '../../Services/user_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/hive_service.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/simple_loader.dart';

/// Settings → Live Location: configures the account-wide default
/// (`PATCH /me { share_live_location }`) and the local preset duration
/// (`15 min`, `1 h`, `2 h`, `8 h`, `12 h`).
class LiveLocationSettingsScreen extends StatefulWidget {
  const LiveLocationSettingsScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<LiveLocationSettingsScreen> createState() =>
      _LiveLocationSettingsScreenState();
}

class _LiveLocationSettingsScreenState
    extends State<LiveLocationSettingsScreen> {
  late bool _shareDefault = HiveService.userProfile?.shareLiveLocation ?? false;
  late int _trackingMinutes = HiveService.trackingMinutes;
  bool _isSaving = false;

  Future<void> _onToggleDefault(bool value) async {
    if (_isSaving) return;
    final previous = _shareDefault;
    setState(() {
      _shareDefault = value;
      _isSaving = true;
    });

    final (user, response) = await UserService.updateShareLiveLocation(value);
    if (!mounted) return;

    setState(() {
      _isSaving = false;
      if (user != null) {
        _shareDefault = user.shareLiveLocation;
        HiveService.setHomeShareLiveLocation(user.shareLiveLocation);
      } else {
        _shareDefault = previous;
      }
    });

    if (user == null) {
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message.isEmpty
            ? 'Could not update live location preference.'
            : response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
    }
  }

  Future<void> _onSelectMinutes(int minutes) async {
    setState(() => _trackingMinutes = minutes);
    await HiveService.setTrackingMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.isDarkMode;
    final bgColor = isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;
    final cardColor = isDarkMode
        ? const Color(0xFF262626)
        : const Color(0xFFF6F6F6);
    final borderColor = textColor.withValues(alpha: 0.08);

    return LoadingOverlay(
      isLoading: _isSaving,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button header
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

                // Title: Live Location
                Text(
                  'Live Location',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),
                SizedBox(height: 1.5.h),

                // Description
                Text(
                  'Let your emergency contacts follow your movement on a live map '
                  'while an alert is open. You stay in control and can start or '
                  'stop sharing anytime.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: subtextColor,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 3.h),

                // Account default toggle
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 4.w,
                    vertical: 1.8.h,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColor.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.share_location_outlined,
                          color: AppColor.primary,
                          size: 22,
                        ),
                      ),
                      SizedBox(width: 3.5.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Share my live location when I send an alert',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                            SizedBox(height: 0.4.h),
                            Text(
                              'Saved to your account as the default for new calls.',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12.5,
                                color: subtextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Switch.adaptive(
                        value: _shareDefault,
                        activeTrackColor: AppColor.primary,
                        onChanged: _onToggleDefault,
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 3.h),
                Text(
                  'Sharing Duration',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 0.6.h),
                Text(
                  'Choose how long your live location stays active before ending '
                  'automatically. Kept on this phone as your default.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    color: subtextColor,
                  ),
                ),
                SizedBox(height: 1.6.h),

                // Duration preset list
                ...HiveService.trackingMinutePresets.map((minutes) {
                  final selected = _trackingMinutes == minutes;
                  final label = formatTrackingDuration(minutes);
                  final isServerDefault = minutes == 120;
                  return Padding(
                    padding: EdgeInsets.only(bottom: 1.2.h),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _onSelectMinutes(minutes),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4.w,
                          vertical: 1.6.h,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColor.primary.withValues(alpha: 0.1)
                              : cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected ? AppColor.primary : borderColor,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: selected ? AppColor.primary : subtextColor,
                              size: 20,
                            ),
                            SizedBox(width: 3.w),
                            Expanded(
                              child: Text(
                                isServerDefault ? '$label (Default)' : label,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 14.5,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
