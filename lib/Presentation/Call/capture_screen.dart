import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/core/api_constants.dart';
import '../../Data/core/api_functions.dart';
import '../../Services/alert_dispatch_tracker.dart';
import '../../Services/device_settings.dart';
import '../../Services/emergency_report_sender.dart';
import '../../Services/evidence_recorder.dart';
import '../../Services/fake_call_coordinator.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/hive_service.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/upgrade_required_sheet.dart';

/// Shown after the user answers the fake call. It opens the back camera with
/// the flash off, captures 3 photos or a 5 s video (per the Home choice),
/// and uploads them with `POST /fake-calls/{id}/answered`.
///
/// Once the server has the files (202), it goes back to Home at once and the
/// result is shown there later.
///
/// "Reject Call" works for every kind (call, alarm, event). Tapped before
/// the answered call is made, it stops the capture and declines the call
/// instead (`POST /fake-calls/{id}/declined`). Once the upload has started it
/// is grey until the alert is sent, then it just closes the screen.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, this.fakeCallId, this.captureVideoOverride});

  /// Server id from `POST /fake-calls`; the capture is uploaded to it.
  final int? fakeCallId;

  /// When null, reads the Photo/Video choice from [HiveService.captureVideo].
  final bool? captureVideoOverride;

  /// How long "Message Sent" stays before it closes by itself and the app
  /// goes to the background; the user does not have to tap OK.
  static const Duration messageSentShownFor = AppBottomSheet.successShownFor;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  CameraController? _controller;

  /// Set once capture and upload are over (either way).
  bool _finished = false;

  /// The alert was sent: Reject Call turns red and can be tapped.
  bool _sent = false;

  /// `POST …/answered` has started: the call can no longer be declined, so
  /// Reject Call is grey until the alert is sent.
  bool _answering = false;

  /// Reject Call was tapped before the answered call: capture stops and
  /// the call is declined instead (never both APIs for one call).
  bool _declined = false;

  bool _isDeclined() => _declined;

  // Capture progress, shown on the preview only (never delays the flow).
  int _photosTaken = 0;
  bool _flash = false;
  bool _recording = false;
  bool _videoDone = false;

  static const String _callNotFound =
      'This call could not be found. Please start a new call.';

  bool get _captureVideo =>
      widget.captureVideoOverride ?? HiveService.captureVideo;

  @override
  void initState() {
    super.initState();
    _run();
  }

  /// The camera is taking photos / recording; if the screen closes now
  /// (mid-call decline), [_run] releases the camera once it has stopped.
  bool _capturing = false;

  @override
  void dispose() {
    if (!_capturing) _controller?.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final controller = await EvidenceRecorder.createController(
      recordAudio: _captureVideo,
    );
    // Declined (screen closed) while the camera was opening.
    if (!mounted || _declined) {
      await controller?.dispose();
      return;
    }
    if (controller == null) {
      _showFailure(
        'The camera could not be opened. Please check the camera permission '
        'and try again.',
      );
      return;
    }
    setState(() => _controller = controller);

    // Read the location while the camera captures, not after.
    final position = EmergencyReportSender.currentPosition();

    _capturing = true;
    final evidence = _captureVideo
        ? await EvidenceRecorder.captureVideo(
            controller,
            onRecordingStarted: () => _update(() => _recording = true),
            onRecordingStopped: () => _update(() {
              _recording = false;
              _videoDone = true;
            }),
            isCancelled: _isDeclined,
          )
        : await EvidenceRecorder.capturePhotos(
            controller,
            onPhotoTaken: _onPhotoTaken,
            isCancelled: _isDeclined,
          );

    _capturing = false;
    if (!mounted) await controller.dispose(); // Closed while capturing.

    // Declined: nothing is uploaded; the location result is just dropped.
    if (_declined) {
      await deleteEvidenceFiles(evidence);
      return;
    }

    final fakeCallId = widget.fakeCallId;
    if (fakeCallId == null) {
      await deleteEvidenceFiles(evidence);
      if (mounted) _showFailure(_callNotFound);
      return;
    }

    final response = await EmergencyReportSender.send(
      fakeCallId: fakeCallId,
      evidence: evidence,
      position: position,
      beforeAnswer: _startAnswering,
    );
    await deleteEvidenceFiles(evidence);
    if (_declined || !mounted) return;

    final alertId = _sendingAlertId(response);
    if (alertId != null) {
      _onSending(alertId);
    } else if (response.isSuccess) {
      _onSent(response);
    } else {
      _onFailed(response);
    }
  }

  /// Right before `POST …/answered`: false when the user has declined,
  /// otherwise locks Reject Call until the alert is sent. Runs in one step
  /// with the tap check, so answered and declined can never both be called.
  bool _startAnswering() {
    if (_declined) return false;
    _answering = true;
    _update(() {});
    return true;
  }

  /// Reject Call: after the alert was sent it just closes the screen.
  /// Before the answered call it is a mid-call decline: capture stops, any
  /// photos / video are deleted, the location is dropped, and
  /// `POST /fake-calls/{id}/declined` is sent (kept and retried if offline).
  ///
  /// Either way the app then goes to the background (Android), so Ringaroos
  /// is not left on screen.
  void _onRejectCall() {
    if (_sent) {
      _leave();
      DeviceSettings.moveToBackground();
      return;
    }
    if (_answering || _declined || _finished) return;
    _declined = true;
    _finished = true;
    final fakeCallId = widget.fakeCallId;
    if (fakeCallId != null) {
      FakeCallCoordinator.instance.declineCall(fakeCallId);
    }
    _leave();
    DeviceSettings.moveToBackground();
  }

  /// Reject Call is red and tappable while capturing (decline) and after the
  /// alert was sent (close); grey while the upload runs or a message shows.
  bool get _canReject => _sent || (!_answering && !_finished);

  void _update(VoidCallback change) {
    if (mounted) setState(change);
  }

  /// A short white flash and the count; not awaited by the capture.
  void _onPhotoTaken(int count) {
    _update(() {
      _photosTaken = count;
      _flash = true;
    });
    Future<void>.delayed(
      const Duration(milliseconds: 120),
      () => _update(() => _flash = false),
    );
  }

  /// "Photo 2 of 3", "Recording", "Video recorded"; null before anything.
  String? get _captureStatus {
    if (_captureVideo) {
      if (_videoDone) return 'Video recorded';
      return _recording ? 'Recording' : null;
    }
    return _photosTaken == 0 ? null : 'Photo $_photosTaken of 3';
  }

  /// The alert's id when the server answered 202 (`async=1`): the files are
  /// stored and the contacts are being messaged. Read from `alert_id`, or
  /// from `alert.id`.
  static int? _sendingAlertId(ApiResponse response) {
    final data = response.data;
    if (response.statusCode != 202 || data is! Map) return null;
    final alert = data['alert'];
    final id = data['alert_id'] ?? (alert is Map ? alert['id'] : null);
    return id is num ? id.toInt() : int.tryParse('${id ?? ''}');
  }

  /// 202: back to Home right away; the result is shown there once the
  /// server has messaged the contacts ([AlertDispatchTracker]).
  void _onSending(int alertId) {
    AlertDispatchTracker.instance.track(alertId);
    setState(() {
      _finished = true;
      _sent = true;
    });
    _leave();
  }

  /// 200 (also a retry with `already_processed`): show "Message sent" and
  /// enable Reject Call. It closes by itself after [messageSentShownFor]
  /// (or on OK), goes back to Home and sends the app to the background
  /// (Android only; iOS stays on Home). If some contacts were blocked by the plan
  /// (`upgrade_required: true`), the upgrade is offered instead. If some were
  /// skipped by the monthly limit (`limit_reached: true`), it says so.
  Future<void> _onSent(ApiResponse response) async {
    setState(() {
      _finished = true;
      _sent = true;
    });

    final navigator = Navigator.of(context);
    var acknowledged = false;
    final sentText = response.message.isEmpty
        ? 'Message sent Successfully'
        : response.message;
    await AppBottomSheet.show(
      context: context,
      title: 'Message Sent',
      // Some contacts skipped: this month's limit is used up.
      subtitle: response.limitReached
          ? '$sentText\n\n${response.monthlyLimitMessage}'
          : sentText,
      primaryButtonText: 'OK',
      autoCloseAfter: CaptureScreen.messageSentShownFor,
      onPrimaryPressed: () {
        acknowledged = true;
        navigator.pop();
      },
    );
    if (!mounted) return;

    if (acknowledged && !response.suggestsUpgrade) {
      _leave();
      DeviceSettings.moveToBackground();
      return;
    }
    if (response.suggestsUpgrade) {
      UpgradeRequiredSheet.show(
        context,
        message:
            'Some of your contacts could not be alerted on your current plan. '
            'Upgrade to reach all of them.',
      );
    }
  }

  /// Failure answers listed in the API guide for this call.
  void _onFailed(ApiResponse response) {
    // 401 is handled by ApiFun, which has already left this screen.
    if (response.statusCode == 401) return;
    // Some 404s come without a `code` (e.g. the server in debug mode).
    if (response.statusCode == 404) {
      _showFailure(_callNotFound);
      return;
    }

    switch (response.code) {
      case ApiErrorCodes.upgradeRequired:
        // Nothing could be sent because of the plan (the alert is saved).
        setState(() => _finished = true);
        UpgradeRequiredSheet.show(
          context,
          message: response.message,
          replaceCurrentScreen: true,
          onCancel: _leave,
        );
        return;
      case ApiErrorCodes.monthlyLimitReached:
        // Nothing sent: the month's limit is used up. No upgrade screen.
        _showFailure(
          response.monthlyLimitMessage,
          title: 'Monthly Limit Reached',
        );
        return;
      case ApiErrorCodes.deliveryFailed:
        _showFailure('Something went wrong!');
        return;
      case ApiErrorCodes.notFound:
        _showFailure(_callNotFound);
        return;
      case ApiErrorCodes.callDeclined:
      case ApiErrorCodes.callExpired:
        _showFailure('This call can no longer be answered.');
        return;
      case ApiErrorCodes.validationFailed:
        _showFailure(
          response.fieldError('photos') ??
              response.fieldError('photos.0') ??
              response.fieldError('video') ??
              response.message,
        );
        return;
      default:
        // no_active_contacts, verification_required, no internet, …
        // Server errors never show their details ("Something went wrong!").
        _showFailure(
          response.statusCode >= 500
              ? 'Something went wrong!'
              : response.message,
        );
    }
  }

  /// Not sent: OK closes the message and leaves the screen.
  void _showFailure(String message, {String title = 'Could Not Send'}) {
    setState(() => _finished = true);
    final navigator = Navigator.of(context);
    AppBottomSheet.show(
      context: context,
      title: title,
      subtitle: message.isEmpty ? 'Something went wrong!' : message,
      primaryButtonText: 'OK',
      onPrimaryPressed: () {
        navigator.pop(); // Close the sheet
        _leave();
      },
    );
  }

  void _leave() {
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final status = _captureStatus;

    // No leaving with the back button while capturing / uploading.
    return PopScope(
      canPop: _finished,
      child: Scaffold(
        backgroundColor: AppColor.black,
        body: Column(
          children: [
            Expanded(
              child: controller != null && controller.value.isInitialized
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: controller.value.previewSize?.height ?? 1,
                            height: controller.value.previewSize?.width ?? 1,
                            child: CameraPreview(controller),
                          ),
                        ),
                        // Shutter flash after each photo.
                        IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _flash ? 0.7 : 0,
                            duration: const Duration(milliseconds: 100),
                            child: const ColoredBox(color: AppColor.white),
                          ),
                        ),
                        if (status != null)
                          Positioned(
                            top: MediaQuery.paddingOf(context).top + 2.h,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: _CaptureStatusChip(
                                text: status,
                                recording: _recording,
                              ),
                            ),
                          ),
                      ],
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: AppColor.white),
                    ),
            ),
            Container(
              width: double.infinity,
              color: AppColor.black,
              padding: EdgeInsets.symmetric(vertical: 4.h),
              child: Center(
                child: GestureDetector(
                  onTap: _canReject ? _onRejectCall : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 2.h,
                    ),
                    decoration: BoxDecoration(
                      color: _canReject
                          ? AppColor.primary
                          : const Color(0xFFBDBDBD),
                      borderRadius: BorderRadius.circular(40),
                    ),
                    child: Text(
                      'Reject Call',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: AppColor.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "● Recording" in red while the video records, otherwise a tick with
/// "Photo 2 of 3" / "Video recorded".
class _CaptureStatusChip extends StatelessWidget {
  const _CaptureStatusChip({required this.text, required this.recording});

  final String text;
  final bool recording;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColor.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          recording
              ? const Icon(Icons.circle, color: AppColor.primary, size: 12)
              : const Icon(
                  Icons.check_circle,
                  color: AppColor.success,
                  size: 18,
                ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: AppColor.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
