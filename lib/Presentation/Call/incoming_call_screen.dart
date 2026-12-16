import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:app_flutter_ringaroos/Services/device_settings.dart';
import 'package:app_flutter_ringaroos/Services/fake_call_coordinator.dart';
import 'package:app_flutter_ringaroos/Services/ringtone_service.dart';

/// Incoming Call Screen displaying caller info and an interactive
/// slide up (accept) / slide down (decline) gesture button.
class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({
    super.key,
    this.fakeCallId,
    this.callerName,
    this.callerInitial,
  });

  /// Server id from `POST /fake-calls`, used to decline it.
  final int? fakeCallId;
  final String? callerName;
  final String? callerInitial;

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  double _dragOffset = 0.0;

  late AnimationController _animController;
  late Animation<double> _dragAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _animController.addListener(() {
      setState(() {
        _dragOffset = _dragAnimation.value;
      });
    });

    // Show this call over the lock screen and turn the screen on, so a locked
    // phone shows the ringing call like a real incoming call.
    DeviceSettings.setShowOverLockScreen(true);
    _startRingtone();
  }

  // The ringtone chosen in Settings → Choose Ringtone (phone default
  // otherwise). It plays on the alarm stream: on a locked phone the audio
  // system lets the alarm stream play over the lock screen (like a clock
  // app), whereas the ring stream can be suppressed for a non-foreground app,
  // which left the locked call screen silent.
  void _startRingtone() => RingtoneService.playForCall();

  void _stopRingtone() => RingtoneService.stop();

  @override
  void dispose() {
    _stopRingtone();
    _animController.dispose();
    super.dispose();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    // Max drag distance bounded so green button stays cleanly between the texts
    final maxDrag = 7.0.h;
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(-maxDrag, maxDrag);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final threshold = 5.0.h;
    if (_dragOffset < -threshold) {
      _acceptCall();
    } else if (_dragOffset > threshold) {
      _declineCall();
    } else {
      _dragAnimation = Tween<double>(begin: _dragOffset, end: 0.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut),
      );
      _animController.forward(from: 0.0);
    }
  }

  void _acceptCall() {
    _stopRingtone();
    if (mounted) {
      // Answering leads to the capture screen (handled by the coordinator).
      Navigator.pop(context, true);
    }
  }

  void _declineCall() {
    _stopRingtone();
    // Nothing is captured or sent. Runs in the background: the call screen
    // closes at once. Retried on the next app open if it fails.
    final id = widget.fakeCallId;
    if (id != null) FakeCallCoordinator.instance.declineCall(id);
    if (mounted) {
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.colorScheme.onSurface;

    final displayName = widget.callerName ?? HiveService.fakeCallerName;
    final displayInitial =
        widget.callerInitial ??
        (displayName.trim().isNotEmpty
            ? displayName.trim()[0].toUpperCase()
            : 'F');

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

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              // Header back button
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                  child: IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new,
                      color: textColor,
                      size: 5.w,
                    ),
                    onPressed: _declineCall,
                  ),
                ),
              ),

              SizedBox(height: 2.h),

              // Caller Title & Name
              Text(
                'Call from',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
              SizedBox(height: 1.h),
              Text(
                displayName,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),

              SizedBox(height: 4.h),

              // Red Avatar Circle with Letter
              Container(
                width: 35.w,
                height: 35.w,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColor.primary,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33EC3F47),
                      blurRadius: 24,
                      spreadRadius: 4,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    displayInitial,
                    style: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 54,
                      fontWeight: FontWeight.w600,
                      color: AppColor.white,
                    ),
                  ),
                ),
              ),

              const Spacer(),

              // Bounded Slide controls section
              SizedBox(
                height: 26.h,
                width: double.infinity,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Swipe up to answer',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w400,
                        color: textColor.withValues(alpha: 0.7),
                      ),
                    ),
                    GestureDetector(
                      onVerticalDragUpdate: _onVerticalDragUpdate,
                      onVerticalDragEnd: _onVerticalDragEnd,
                      child: Transform.translate(
                        offset: Offset(0, _dragOffset),
                        child: Container(
                          width: 16.w,
                          height: 16.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF4ADE80), // Vibrant green
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF4ADE80,
                                ).withValues(alpha: 0.4),
                                blurRadius: 16,
                                spreadRadius: 2,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.call,
                            color: AppColor.white,
                            size: 8.w,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      'Swipe Down to decline',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w400,
                        color: textColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 4.h),
            ],
          ),
        ),
      ),
    );
  }
}
