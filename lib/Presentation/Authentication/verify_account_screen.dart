import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Data/core/api_constants.dart';
import '../../Data/models/user_model.dart';
import '../../Services/auth_service.dart';
import '../../Services/user_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/hive_service.dart';
import '../../Utils/validators.dart';
import '../Home/home_page.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_text_field.dart';
import '../Widgets/simple_loader.dart';
import 'Widgets/auth_header.dart';
import 'Widgets/auth_scaffold.dart';
import 'login_screen.dart';

/// After sign-in / sign-up: Home when the account is confirmed (or needs no
/// confirmation), otherwise the Verify Account screen. Clears the auth
/// screens from the back stack.
void goAfterSignIn(NavigatorState navigator, UserModel user) {
  navigator.pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => user.needsVerification
          ? const VerifyAccountScreen()
          : const HomePage(),
    ),
    (_) => false,
  );
}

/// Confirms the user's email (link sent by email) and phone (6-digit SMS
/// code), as the API guide's sign-up flow requires. Until both are
/// confirmed, contacts, calls and alerts answer 403 `verification_required`.
class VerifyAccountScreen extends StatefulWidget {
  const VerifyAccountScreen({super.key});

  @override
  State<VerifyAccountScreen> createState() => _VerifyAccountScreenState();
}

class _VerifyAccountScreenState extends State<VerifyAccountScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  UserModel? _user = HiveService.userProfile;
  bool _isLoading = false;

  Timer? _emailTimer;
  Timer? _phoneTimer;
  DateTime? _emailTimerEnd;
  DateTime? _phoneTimerEnd;
  int _emailSeconds = 60;
  int _phoneSeconds = 60;

  bool get _emailVerified => _user?.verification?.emailVerified ?? false;
  bool get _phoneVerified => _user?.verification?.phoneVerified ?? false;
  bool get _isVerificationComplete =>
      (_user?.verification?.isComplete ?? false) ||
      (_emailVerified && _phoneVerified);

  void _startEmailTimer([int seconds = 60]) {
    _emailTimer?.cancel();
    _emailTimerEnd = DateTime.now().add(Duration(seconds: seconds));
    setState(() => _emailSeconds = seconds);
    _emailTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining =
          _emailTimerEnd?.difference(DateTime.now()).inSeconds ?? 0;
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _emailSeconds = 0;
          _emailTimerEnd = null;
        });
      } else {
        setState(() => _emailSeconds = remaining);
      }
    });
  }

  void _startPhoneTimer([int seconds = 60]) {
    _phoneTimer?.cancel();
    _phoneTimerEnd = DateTime.now().add(Duration(seconds: seconds));
    setState(() => _phoneSeconds = seconds);
    _phoneTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining =
          _phoneTimerEnd?.difference(DateTime.now()).inSeconds ?? 0;
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _phoneSeconds = 0;
          _phoneTimerEnd = null;
        });
      } else {
        setState(() => _phoneSeconds = remaining);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_emailVerified) _startEmailTimer();
    if (!_phoneVerified) _startPhoneTimer();
    // The email link may already have been opened (e.g. on a computer).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final success = await _refresh();
      if (success && mounted && _isVerificationComplete) {
        _goHome();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _emailTimer?.cancel();
    _phoneTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  /// Back from the mail app / browser after opening the link: re-check.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_emailTimerEnd != null) {
        final remaining = _emailTimerEnd!.difference(DateTime.now()).inSeconds;
        setState(() => _emailSeconds = remaining > 0 ? remaining : 0);
        if (_emailSeconds == 0) _emailTimer?.cancel();
      }
      if (_phoneTimerEnd != null) {
        final remaining = _phoneTimerEnd!.difference(DateTime.now()).inSeconds;
        setState(() => _phoneSeconds = remaining > 0 ? remaining : 0);
        if (_phoneSeconds == 0) _phoneTimer?.cancel();
      }
      if (!_isLoading) {
        _refresh().then((success) {
          if (success && mounted && _isVerificationComplete) {
            _goHome();
          }
        });
      }
    }
  }

  /// Runs [request] behind the loader; shows the error (and returns null)
  /// if it fails.
  Future<T?> _run<T>(Future<T> Function() request) async {
    setState(() => _isLoading = true);
    final result = await request();
    if (mounted) setState(() => _isLoading = false);
    return result;
  }

  /// `GET /me` to pick up the latest confirmation state.
  Future<bool> _refresh() async {
    final result = await _run(UserService.fetchMe);
    if (result == null || !mounted) return false;
    final (user, response) = result;
    if (user == null) {
      ApiErrorSheet.show(context, response);
      return false;
    }
    setState(() => _user = user);
    if (_emailVerified) {
      _emailTimer?.cancel();
      _emailTimer = null;
      _emailTimerEnd = null;
    }
    if (_phoneVerified) {
      _phoneTimer?.cancel();
      _phoneTimer = null;
      _phoneTimerEnd = null;
    }
    return true;
  }

  Future<void> _resendEmail() async {
    if (_emailSeconds > 0) return;
    final response = await _run(() => AuthService.resendVerification('email'));
    if (response == null || !mounted) return;
    if (!response.isSuccess) {
      ApiErrorSheet.show(context, response);
      return;
    }
    _startEmailTimer();
    _showMessage(
      response.message.isEmpty ? 'Verification email sent.' : response.message,
    );
  }

  /// The server texts the code when the account is created, so the code
  /// field is shown straight away; this only sends a new one
  /// (`POST /verification/resend` with `phone`).
  Future<void> _resendCode() async {
    if (_phoneSeconds > 0) return;
    final response = await _run(() => AuthService.resendVerification('phone'));
    if (response == null || !mounted) return;
    if (!response.isSuccess) {
      ApiErrorSheet.show(context, response);
      return;
    }
    _startPhoneTimer();
    _showMessage('A new 6-digit code has been sent to your phone by SMS.');
  }

  Future<void> _confirmCode() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final response = await _run(
      () => AuthService.confirmPhoneCode(_codeController.text.trim()),
    );
    if (response == null || !mounted) return;
    if (!response.isSuccess) {
      ApiErrorSheet.show(context, response, fields: const ['code']);
      return;
    }
    _codeController.clear();
    final refreshed = await _refresh();
    if (refreshed && mounted && _isVerificationComplete) {
      _goHome();
    }
  }

  /// Re-checks with `GET /me`; goes to Home once everything is confirmed.
  Future<void> _continue() async {
    if (!await _refresh() || !mounted) return;
    if (_isVerificationComplete) {
      _goHome();
      return;
    }
    final pending = [
      if (!_emailVerified) 'email',
      if (!_phoneVerified) 'phone number',
    ].join(' and ');
    _showMessage('Please confirm your $pending first.');
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const HomePage()),
      (_) => false,
    );
  }

  void _showMessage(String message) {
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message,
      primaryButtonText: 'Ok',
    );
  }

  void _showLogoutDialog() {
    AppBottomSheet.show(
      context: context,
      title: 'Log Out',
      subtitle: 'Are you sure you want to log out?',
      secondaryButtonText: 'Cancel',
      primaryButtonText: 'Log Out',
      onPrimaryPressed: () {
        Navigator.pop(context); // Close bottom sheet
        _logout();
      },
    );
  }

  Future<void> _logout() async {
    final navigator = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black26,
      builder: (_) => PopScope(canPop: false, child: showSimpleLoaderOverlay()),
    );

    final response = await AuthService.logoutAndClear();

    if (response.statusCode == 401 ||
        response.code == ApiErrorCodes.unauthenticated) {
      return;
    }

    if (!response.isSuccess) {
      navigator.pop(); // Close the loader
      if (response.code == ApiErrorCodes.noInternet) return;
      if (!mounted) return;
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.message,
        primaryButtonText: 'Ok',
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
    final email = _user?.email ?? '';
    final phone = _user?.phone ?? '';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        SystemNavigator.pop();
      },
      child: LoadingOverlay(
        isLoading: _isLoading,
        child: AuthScaffold(
          automaticallyImplyLeading: false,
          formKey: _formKey,
          content: [
            const AuthHeader(
              title: 'Verify Your Account',
              description:
                  'Confirm your email and phone number so you can add contacts '
                  'and send alerts.',
            ),
            _VerificationCard(
              icon: Icons.email_outlined,
              title: 'Email',
              isVerified: _emailVerified,
              description: email.isEmpty
                  ? 'Open the confirmation link we emailed you.'
                  : 'Open the confirmation link we sent to $email, then tap '
                        'Continue.',
              children: [
                if (!_emailVerified)
                  _LinkButton(
                    text: _emailSeconds > 0
                        ? 'Resend email in ${_emailSeconds}s'
                        : 'Resend email',
                    isEnabled: _emailSeconds == 0,
                    onTap: _resendEmail,
                  ),
              ],
            ),
            SizedBox(height: 2.h),
            _VerificationCard(
              icon: Icons.phone_iphone,
              title: 'Phone',
              isVerified: _phoneVerified,
              description: phone.isEmpty
                  ? 'Enter the 6-digit code we sent to your phone by SMS.'
                  : 'Enter the 6-digit code we sent to $phone by SMS.',
              children: [
                // The code was texted at sign-up: enter it straight away.
                if (!_phoneVerified) ...[
                  SizedBox(height: 1.h),
                  AppTextField(
                    label: 'Verification Code',
                    hint: 'Enter 6-digit code',
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    validator: Validators.otp,
                  ),
                  SizedBox(height: 1.5.h),
                  AppElevatedButton(text: 'Verify', onPressed: _confirmCode),
                  _LinkButton(
                    text: _phoneSeconds > 0
                        ? "Didn't get it? Resend code in ${_phoneSeconds}s"
                        : "Didn't get it? Resend code",
                    isEnabled: _phoneSeconds == 0,
                    onTap: _resendCode,
                  ),
                ],
              ],
            ),
          ],
          footer: [
            SizedBox(height: 4.h),
            AppElevatedButton(text: 'Continue', onPressed: _continue),
            SizedBox(height: 1.5.h),
            Center(
              child: TextButton(
                onPressed: _showLogoutDialog,
                child: Text(
                  'Log Out',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
            SizedBox(height: 2.h),
          ],
        ),
      ),
    );
  }
}

/// One confirmation step: icon, title, Verified / Pending badge, text and
/// its actions.
class _VerificationCard extends StatelessWidget {
  const _VerificationCard({
    required this.icon,
    required this.title,
    required this.isVerified,
    required this.description,
    this.children = const [],
  });

  final IconData icon;
  final String title;
  final bool isVerified;
  final String description;
  final List<Widget> children;

  static const Color _green = Color(0xFF22C55E);
  static const Color _amber = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurface;
    final statusColor = isVerified ? _green : _amber;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: textColor.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColor.primary, size: 22),
              SizedBox(width: 2.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              Icon(
                isVerified ? Icons.check_circle : Icons.schedule,
                color: statusColor,
                size: 18,
              ),
              SizedBox(width: 1.w),
              Text(
                isVerified ? 'Verified' : 'Pending',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 1.h),
          Text(
            isVerified ? 'Confirmed.' : description,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              height: 1.4,
              color: textColor.withValues(alpha: 0.75),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Action link, e.g. "Resend email", with enabled/disabled styling.
class _LinkButton extends StatelessWidget {
  const _LinkButton({
    required this.text,
    required this.onTap,
    this.isEnabled = true,
  });

  final String text;
  final VoidCallback onTap;
  final bool isEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isEnabled
        ? AppColor.primary
        : theme.colorScheme.onSurface.withValues(alpha: 0.45);

    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: isEnabled ? onTap : null,
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size(0, 4.h),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: color,
            decoration: isEnabled
                ? TextDecoration.underline
                : TextDecoration.none,
            decorationColor: color,
          ),
        ),
      ),
    );
  }
}
