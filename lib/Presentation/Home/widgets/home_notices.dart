import 'package:app_flutter_ringaroos/Services/live_location_service.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

/// "Alarm scheduled for 10:30 PM   [Cancel]" on one line, under the Home
/// buttons while a call / alarm / event is scheduled. Kept to one line so
/// Home still fits on one screen.
class ScheduledNotice extends StatelessWidget {
  const ScheduledNotice({
    super.key,
    required this.isDarkMode,
    required this.text,
    required this.cancelTooltip,
    required this.onCancel,
  });

  final bool isDarkMode;

  /// e.g. "Alarm scheduled for 10:30 PM".
  final String text;

  /// e.g. "Cancel Scheduled Alarm" (screen readers).
  final String cancelTooltip;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final color = (isDarkMode ? AppColor.white : AppColor.black).withValues(
      alpha: 0.7,
    );
    return Padding(
      padding: EdgeInsets.only(top: 1.5.h, left: 6.w, right: 6.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: color),
            ),
          ),
          SizedBox(width: 3.w),
          Semantics(
            label: cancelTooltip,
            excludeSemantics: true,
            button: true,
            child: _CompactOutlinedButton(text: 'Cancel', onPressed: onCancel),
          ),
        ],
      ),
    );
  }
}

/// A small pill button (36 high) for the Home cards.
class _CompactOutlinedButton extends StatelessWidget {
  const _CompactOutlinedButton({
    required this.text,
    required this.onPressed,
    this.expand = false,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColor.primary,
        minimumSize: Size(expand ? double.infinity : 0, 36),
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        shape: const StadiumBorder(),
        side: const BorderSide(color: AppColor.primary, width: 1.5),
        // From the theme so it is Poppins like the rest of the app.
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: Text(text),
    );
  }
}

/// Which live-location card Home shows.
enum LiveLocationCardMode {
  /// Sharing now: banner + Stop sharing.
  active,

  /// An earlier alert didn't share location: presets + Start sharing.
  startForPreviousAlert,

  /// Before a call: switch + presets.
  beforeCall,
}

/// The live-location card on Home, in its three states.
class LiveLocationCard extends StatelessWidget {
  const LiveLocationCard({
    super.key,
    required this.isDarkMode,
    required this.mode,
    required this.selectedMinutes,
    required this.onSelectMinutes,
    this.busy = false,
    this.activeDetail,
    this.onStop,
    this.onStart,
    this.onClose,
    this.shareSwitch = false,
    this.onShareSwitch,
  });

  final bool isDarkMode;
  final LiveLocationCardMode mode;
  final int selectedMinutes;
  final ValueChanged<int> onSelectMinutes;
  final bool busy;

  /// [LiveLocationCardMode.active]: "Sharing for 1 h • Ends at 10:30 PM".
  final String? activeDetail;
  final VoidCallback? onStop;

  /// [LiveLocationCardMode.startForPreviousAlert].
  final VoidCallback? onStart;
  final VoidCallback? onClose;

  /// [LiveLocationCardMode.beforeCall].
  final bool shareSwitch;
  final ValueChanged<bool>? onShareSwitch;

  Color get _textColor => isDarkMode ? AppColor.white : AppColor.black;

  @override
  Widget build(BuildContext context) {
    final textColor = _textColor;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6.w),
      child: switch (mode) {
        LiveLocationCardMode.active => _active(textColor),
        LiveLocationCardMode.startForPreviousAlert => _startCard(textColor),
        LiveLocationCardMode.beforeCall => _beforeCall(textColor),
      },
    );
  }

  BoxDecoration _cardDecoration(Color textColor) => BoxDecoration(
    color: isDarkMode ? const Color(0xFF262626) : const Color(0xFFF6F6F6),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: textColor.withValues(alpha: 0.08)),
  );

  Widget _title(Color textColor, String text) => Text(
    text,
    style: TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
      color: textColor,
    ),
  );

  Widget _active(Color textColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.h),
      decoration: BoxDecoration(
        color: AppColor.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColor.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.my_location, color: AppColor.primary, size: 18),
          SizedBox(width: 2.5.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sharing your location',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                if (activeDetail != null) ...[
                  SizedBox(height: 0.3.h),
                  Text(
                    activeDetail!,
                    style: TextStyle(
                      fontSize: 12,
                      color: textColor.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: busy ? null : onStop,
            child: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColor.primary,
                    ),
                  )
                : const Text(
                    'Stop sharing',
                    style: TextStyle(
                      color: AppColor.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _startCard(Color textColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.h),
      decoration: _cardDecoration(textColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColor.primary,
                size: 20,
              ),
              SizedBox(width: 2.5.w),
              Expanded(
                child: _title(
                  textColor,
                  'Share live location for your previous alert',
                ),
              ),
              // Dismiss: forget the previous alert and show the default
              // switch card again.
              IconButton(
                tooltip: 'Close',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 20, color: textColor),
                onPressed: busy ? null : onClose,
              ),
            ],
          ),
          SizedBox(height: 0.8.h),
          _presets(textColor),
          SizedBox(height: 1.h),
          _CompactOutlinedButton(
            text: busy ? 'Starting sharing…' : 'Start sharing',
            onPressed: busy ? null : onStart,
            expand: true,
          ),
        ],
      ),
    );
  }

  Widget _beforeCall(Color textColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.h),
      decoration: _cardDecoration(textColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColor.primary,
                size: 20,
              ),
              SizedBox(width: 2.5.w),
              Expanded(
                child: _title(
                  textColor,
                  'Share my live location with my contacts',
                ),
              ),
              Switch.adaptive(
                value: shareSwitch,
                activeTrackColor: AppColor.primary,
                onChanged: onShareSwitch,
              ),
            ],
          ),
          SizedBox(height: 0.8.h),
          _presets(textColor),
        ],
      ),
    );
  }

  Widget _presets(Color textColor) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final minutes in HiveService.trackingMinutePresets)
          GestureDetector(
            onTap: () => onSelectMinutes(minutes),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selectedMinutes == minutes
                    ? AppColor.primary
                    : textColor.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                formatTrackingDuration(minutes),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selectedMinutes == minutes
                      ? AppColor.white
                      : textColor,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
