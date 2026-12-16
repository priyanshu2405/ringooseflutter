import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/generated/assets.dart';

/// Rotatable Timer Circle widget allowing users to select 1 to 60 minutes
/// (or seconds, with [inSeconds]: iOS) by dragging the kangaroo knob around
/// the circular track.
class TimerCircle extends StatelessWidget {
  final bool isDarkMode;
  final int selectedValue;
  final ValueChanged<int> onChanged;

  /// Seconds instead of minutes (iOS, per the PDF).
  final bool inSeconds;

  const TimerCircle({
    super.key,
    required this.isDarkMode,
    required this.selectedValue,
    required this.onChanged,
    this.inSeconds = false,
  });

  int get _value => selectedValue.clamp(1, 60);

  /// "05:00" (5 minutes) or "00:05" (5 seconds); 60 seconds is "01:00".
  String get _formattedTime {
    String two(int n) => n.toString().padLeft(2, '0');
    if (!inSeconds) return '${two(_value)}:00';
    return '${two(_value ~/ 60)}:${two(_value % 60)}';
  }

  double get _progress {
    return (_value / 60.0).clamp(0.0, 1.0);
  }

  void _handlePan(Offset localPosition, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;

    // Calculate angle from 12 o'clock (top)
    double angle = math.atan2(dy, dx) + (math.pi / 2);
    if (angle < 0) {
      angle += 2 * math.pi;
    }

    final fraction = angle / (2 * math.pi);
    int value = (fraction * 60).round();
    if (value <= 0) value = 60;
    value = value.clamp(1, 60);

    onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;

    // Total bounding container size to allow 360 degree knob rotation
    final containerSize = 78.w;
    final trackDiameter = 66.w;
    final trackRadius = trackDiameter / 2;
    final knobSize = 16.w;

    // Angle in radians for the current value (from top 12 o'clock)
    final angle = (_progress * 2 * math.pi);

    // Calculate knob position relative to center of container
    final centerX = containerSize / 2;
    final centerY = containerSize / 2;
    final knobCenterX = centerX + trackRadius * math.sin(angle);
    final knobCenterY = centerY - trackRadius * math.cos(angle);

    final knobLeft = knobCenterX - (knobSize / 2);
    final knobTop = knobCenterY - (knobSize / 2);

    return GestureDetector(
      onPanStart: (details) =>
          _handlePan(details.localPosition, Size(containerSize, containerSize)),
      onPanUpdate: (details) =>
          _handlePan(details.localPosition, Size(containerSize, containerSize)),
      onTapDown: (details) =>
          _handlePan(details.localPosition, Size(containerSize, containerSize)),
      child: SizedBox(
        width: containerSize,
        height: containerSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Background Track Circle & Progress Arc
            Container(
              width: trackDiameter,
              height: trackDiameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDarkMode
                    ? const Color(0xFF2C2525)
                    : const Color(0xFFFBECEF),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: trackDiameter,
                    height: trackDiameter,
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 4.5.w,
                      backgroundColor: isDarkMode
                          ? const Color(0xFF3A3A3C)
                          : const Color(0xFFEEF2F6),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColor.primary,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formattedTime,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: textColor,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        inSeconds ? 'Seconds' : 'Minutes',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Rotating Ringaroos Kangaroo Knob Button
            Positioned(
              left: knobLeft,
              top: knobTop,
              width: knobSize,
              height: knobSize,
              child: Image.asset(Assets.icPngKangarooBtn, fit: BoxFit.contain),
            ),
          ],
        ),
      ),
    );
  }
}
