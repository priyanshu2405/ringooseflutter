import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/core/api_constants.dart';
import '../../Services/ringtone_service.dart';
import '../../Services/user_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/simple_loader.dart';

/// Settings → Choose Ringtone: the ringtone the fake call rings with — the
/// phone's own, or one bundled with the app ([RingtoneService.ringtones]).
/// Saved with `PATCH /me {"ringtone": id}` (null = default).
class ChooseRingtoneScreen extends StatefulWidget {
  const ChooseRingtoneScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<ChooseRingtoneScreen> createState() => _ChooseRingtoneScreenState();
}

class _ChooseRingtoneScreenState extends State<ChooseRingtoneScreen> {
  /// Selected ringtone id; null = the phone's default ringtone.
  String? _selected = RingtoneService.selected?.id;

  /// The id of the ringtone being previewed.
  String? _playingId;

  bool _isSaving = false;

  @override
  void dispose() {
    RingtoneService.stop();
    super.dispose();
  }

  void _togglePreview(AppRingtone ringtone) {
    RingtoneService.stop();
    if (_playingId == ringtone.id) {
      setState(() => _playingId = null);
      return;
    }
    RingtoneService.preview(ringtone);
    setState(() => _playingId = ringtone.id);
  }

  Future<void> _save() async {
    RingtoneService.stop();
    setState(() {
      _playingId = null;
      _isSaving = true;
    });
    final (user, response) = await UserService.updateRingtone(_selected);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (user == null) {
      // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
      if (response.code != ApiErrorCodes.noInternet &&
          response.statusCode != 401) {
        ApiErrorSheet.show(context, response, isDarkMode: widget.isDarkMode);
      }
      return;
    }
    Navigator.pop(context);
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

    Widget sectionTitle(String text) => Padding(
      padding: EdgeInsets.only(top: 2.5.h, bottom: 1.2.h),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );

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
                  'Choose Ringtone',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),
                SizedBox(height: 1.5.h),
                Text(
                  'Pick the ringtone your fake call rings with. Tap ▶ to '
                  'preview. By default, your phone\'s ringtone is used.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    height: 1.4,
                    color: subtextColor,
                  ),
                ),
                sectionTitle('Default'),
                _RingtoneTile(
                  title: 'Phone Ringtone',
                  subtitle: 'Your phone\'s ringtone',
                  isSelected: _selected == null,
                  isPlaying: false,
                  isDarkMode: isDarkMode,
                  onTap: () => setState(() => _selected = null),
                ),
                sectionTitle('Ringaroos Ringtones'),
                for (final ringtone in RingtoneService.ringtones)
                  _RingtoneTile(
                    title: ringtone.title,
                    isSelected: _selected == ringtone.id,
                    isPlaying: _playingId == ringtone.id,
                    isDarkMode: isDarkMode,
                    onTap: () => setState(() => _selected = ringtone.id),
                    onPlay: () => _togglePreview(ringtone),
                  ),
                SizedBox(height: 3.h),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
            child: AppElevatedButton(text: 'Save', onPressed: _save),
          ),
        ),
      ),
    );
  }
}

/// One ringtone row: radio, name (and note), preview button.
class _RingtoneTile extends StatelessWidget {
  const _RingtoneTile({
    required this.title,
    required this.isSelected,
    required this.isPlaying,
    required this.isDarkMode,
    required this.onTap,
    this.subtitle,
    this.onPlay,
  });

  final String title;
  final String? subtitle;
  final bool isSelected;
  final bool isPlaying;
  final bool isDarkMode;
  final VoidCallback onTap;

  /// Null hides the preview button.
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;
    final borderColor = isSelected
        ? AppColor.primary
        : (isDarkMode ? AppColor.darkBorder : AppColor.lightBorder);
    final radius = BorderRadius.circular(14);

    return Container(
      margin: EdgeInsets.only(bottom: 1.2.h),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColor.darkSurface : AppColor.white,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: EdgeInsets.only(left: 4.w, right: 1.w),
          onTap: onTap,
          leading: Icon(
            isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: isSelected ? AppColor.primary : subtextColor,
          ),
          title: Text(
            title,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: subtextColor,
                  ),
                ),
          trailing: onPlay == null
              ? null
              : IconButton(
                  onPressed: onPlay,
                  icon: Icon(
                    isPlaying
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline,
                    color: AppColor.primary,
                    size: 7.w,
                  ),
                ),
        ),
      ),
    );
  }
}
