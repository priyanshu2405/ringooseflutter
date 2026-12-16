import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Services/device_settings.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_coordinator.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_notifications.dart';
import 'package:app_flutter_ringaroos/Services/ringtone_service.dart';

/// Ringing fake alarm: the time, its label, and Snooze / Dismiss.
///
/// Rings with the fake call's sound and shows over the lock screen, like the
/// incoming call. Snooze and Dismiss both answer it: they lead to the capture
/// step (pop with `true`) and the alarm does not ring again. Back declines
/// it (pop with `false`): nothing is captured or sent.
///
/// [FakeAlarmScreen.event]: the event reminder, shown when it goes off on a
/// locked phone (its notification already made the sound, so it is silent).
class FakeAlarmScreen extends StatefulWidget {
  const FakeAlarmScreen({
    super.key,
    this.fakeCallId,
    this.label = FakeCallNotifications.alarmLabel,
  }) : isEvent = false,
       detail = null;

  const FakeAlarmScreen.event({
    super.key,
    this.fakeCallId,
    required String title,
    required String this.detail,
  }) : label = title,
       isEvent = true;

  /// Server id from `POST /fake-calls`, used to decline it.
  final int? fakeCallId;

  /// The alarm's label, or the event's title.
  final String label;

  /// The event's line under its title ("Starts in 5 minutes").
  final String? detail;

  final bool isEvent;

  @override
  State<FakeAlarmScreen> createState() => _FakeAlarmScreenState();
}

class _FakeAlarmScreenState extends State<FakeAlarmScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Timer _clock;
  DateTime _now = DateTime.now();

  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  bool _done = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    // Like the incoming call: over the lock screen, screen on, same sound.
    DeviceSettings.setShowOverLockScreen(true);
    if (!widget.isEvent) RingtoneService.playForCall();
  }

  @override
  void dispose() {
    RingtoneService.stop();
    _clock.cancel();
    _pulse.dispose();
    super.dispose();
  }

  /// Snooze or Dismiss: either one starts the capture step and sends the
  /// alert once (the alarm does not ring again).
  void _onAction() {
    if (_done) return;
    _done = true;
    RingtoneService.stop();
    Navigator.pop(context, true);
  }

  /// Back: declined. Nothing is captured or sent; retried on the next app
  /// open if the request fails.
  void _onBack() {
    if (_done) return;
    _done = true;
    RingtoneService.stop();
    final id = widget.fakeCallId;
    if (id != null) FakeCallCoordinator.instance.declineCall(id);
    Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.colorScheme.onSurface;

    final hour = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
    final minute = _now.minute.toString().padLeft(2, '0');
    final period = _now.hour < 12 ? 'AM' : 'PM';
    final date =
        '${_weekdays[_now.weekday - 1]}, ${_months[_now.month - 1]} '
        '${_now.day}';

    // Same backgrounds as the incoming call screen.
    final bgGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1F1B1C), Color(0xFF121011)],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFFFF2F4)],
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.w),
              child: Column(
                children: [
                  SizedBox(height: 8.h),

                  // Pulsing alarm icon
                  ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1.08).animate(
                      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
                    ),
                    child: Container(
                      width: 26.w,
                      height: 26.w,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColor.primary,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x33EC3F47),
                            blurRadius: 24,
                            spreadRadius: 6,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Icon(
                        widget.isEvent
                            ? CupertinoIcons.calendar
                            : CupertinoIcons.alarm_fill,
                        color: AppColor.white,
                        size: 12.w,
                      ),
                    ),
                  ),

                  SizedBox(height: 5.h),

                  // Time
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$hour:$minute',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                          color: textColor,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Text(
                        period,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    date,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 15,
                      color: textColor.withValues(alpha: 0.7),
                    ),
                  ),

                  SizedBox(height: 3.h),

                  // Label (event: title and its line)
                  Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  if (widget.detail case final detail?
                      when detail.isNotEmpty) ...[
                    SizedBox(height: 0.8.h),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        color: textColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ],

                  const Spacer(),

                  // Snooze / Dismiss
                  Row(
                    children: [
                      Expanded(
                        child: _AlarmButton(
                          label: 'Snooze',
                          icon: CupertinoIcons.zzz,
                          filled: false,
                          textColor: textColor,
                          onTap: _onAction,
                        ),
                      ),
                      SizedBox(width: 5.w),
                      Expanded(
                        child: _AlarmButton(
                          label: 'Dismiss',
                          icon: Icons.alarm_off,
                          filled: true,
                          textColor: textColor,
                          onTap: _onAction,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 6.h),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Large pill button: outlined (Snooze) or red (Dismiss).
class _AlarmButton extends StatelessWidget {
  const _AlarmButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = filled ? AppColor.white : textColor;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 7.5.h,
        decoration: BoxDecoration(
          color: filled ? AppColor.primary : AppColor.transparent,
          borderRadius: BorderRadius.circular(40),
          border: filled
              ? null
              : Border.all(color: textColor.withValues(alpha: 0.4), width: 1.5),
          boxShadow: filled
              ? [
                  BoxShadow(
                    color: AppColor.primary.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            SizedBox(width: 2.w),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
