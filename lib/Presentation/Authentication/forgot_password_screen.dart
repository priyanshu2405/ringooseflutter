import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Services/auth_service.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/phone_number_parser.dart';
import '../../Utils/validators.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_phone_field.dart';
import '../Widgets/app_text_field.dart';
import '../Widgets/simple_loader.dart';
import 'Widgets/auth_header.dart';
import 'Widgets/auth_scaffold.dart';

/// Reset the password by phone, in two steps on one screen:
/// 1. phone number → `POST /password/forgot` texts a 6-digit code;
/// 2. code + new password → `POST /password/reset`.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordKey = GlobalKey<FormFieldState<String>>();
  String _countryCode = 'CA';
  bool _isLoading = false;

  /// Step 2: the code was sent; show the code and new-password fields.
  bool _codeSent = false;

  Timer? _timer;
  DateTime? _timerEnd;
  int _secondsRemaining = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _timerEnd != null) {
      final remaining = _timerEnd!.difference(DateTime.now()).inSeconds;
      setState(() => _secondsRemaining = remaining > 0 ? remaining : 0);
      if (_secondsRemaining == 0) _timer?.cancel();
    }
  }

  void _startTimer([int seconds = 60]) {
    _timer?.cancel();
    _timerEnd = DateTime.now().add(Duration(seconds: seconds));
    setState(() => _secondsRemaining = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = _timerEnd?.difference(DateTime.now()).inSeconds ?? 0;
      if (remaining <= 0) {
        timer.cancel();
        setState(() {
          _secondsRemaining = 0;
          _timerEnd = null;
        });
      } else {
        setState(() => _secondsRemaining = remaining);
      }
    });
  }

  String get _phone => _phoneController.text.trim();
  String get _dialCode => dialCodeFor(_countryCode);

  /// Step 1 (and "Resend code"): `POST /password/forgot`.
  Future<void> _sendCode() async {
    if (_codeSent && _secondsRemaining > 0) return;
    FocusScope.of(context).unfocus();
    if (!_codeSent && !_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final response = await AuthService.forgotPassword(
      phone: _phone,
      phoneCountryCode: _dialCode,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!response.isSuccess) {
      ApiErrorSheet.show(context, response, fields: const ['login']);
      return;
    }
    setState(() => _codeSent = true);
    _startTimer(60);
    // The answer is the same whether or not the account exists.
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: response.message.isEmpty
          ? 'If that phone number exists, a reset code has been sent.'
          : response.message,
      primaryButtonText: 'Ok',
    );
  }

  /// Step 2: `POST /password/reset`. Every signed-in phone is signed out.
  Future<void> _resetPassword() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final response = await AuthService.resetPassword(
      phone: _phone,
      phoneCountryCode: _dialCode,
      code: _codeController.text.trim(),
      newPassword: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!response.isSuccess) {
      // 422: wrong or expired code, or a weak password.
      ApiErrorSheet.show(
        context,
        response,
        fields: const ['code', 'password', 'phone'],
      );
      return;
    }

    final navigator = Navigator.of(context);
    await AppBottomSheet.show(
      context: context,
      title: 'Password Reset',
      subtitle: 'Your password has been reset. Sign in with your new password.',
      primaryButtonText: 'Ok',
      onPrimaryPressed: () => navigator.pop(),
    );
    if (mounted) navigator.pop(); // Back to Sign In
  }

  /// Re-check "Confirm New Password" when the new password changes.
  void _onPasswordChanged(String _) {
    final confirmField = _confirmPasswordKey.currentState;
    if (confirmField != null && (confirmField.value ?? '').isNotEmpty) {
      confirmField.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fieldGap = SizedBox(height: 2.h);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: AuthScaffold(
        formKey: _formKey,
        content: [
          AuthHeader(
            title: 'Forgot Password?',
            description: _codeSent
                ? 'Enter the 6-digit code we sent to $_dialCode $_phone and '
                      'choose a new password.'
                : 'No problem! Just type in your phone number and we will '
                      'send you a code to reset your password.',
          ),
          if (!_codeSent)
            AppPhoneField(
              controller: _phoneController,
              initialCountryCode: _countryCode,
              textInputAction: TextInputAction.done,
              onCountryChanged: (country) {
                if (country.code != null) _countryCode = country.code!;
              },
              validator: Validators.phone,
            )
          else ...[
            AppTextField(
              label: 'Verification Code',
              hint: 'Enter 6-digit code',
              controller: _codeController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              validator: Validators.otp,
            ),
            fieldGap,
            AppTextField(
              label: 'Enter New Password',
              hint: 'Enter New Password',
              controller: _passwordController,
              isPassword: true,
              validator: Validators.newPassword,
              onChanged: _onPasswordChanged,
            ),
            fieldGap,
            AppTextField(
              label: 'Confirm New Password',
              hint: 'Confirm New Password',
              fieldKey: _confirmPasswordKey,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: (value) =>
                  Validators.confirmPassword(value, _passwordController.text),
            ),
            SizedBox(height: 1.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _secondsRemaining == 0 ? _sendCode : null,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size(0, 4.h),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _secondsRemaining > 0
                        ? 'Resend code in ${_secondsRemaining}s'
                        : 'Resend code',
                    style: _linkStyle(
                      context,
                      isEnabled: _secondsRemaining == 0,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _timer?.cancel();
                    _timer = null;
                    _timerEnd = null;
                    _secondsRemaining = 0;
                    _codeSent = false;
                    _codeController.clear();
                  }),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size(0, 4.h),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text('Change number', style: _linkStyle(context)),
                ),
              ],
            ),
          ],
        ],
        footer: [
          SizedBox(height: 4.h),
          AppElevatedButton(
            text: _codeSent ? 'Reset Password' : 'Send Code',
            onPressed: _codeSent ? _resetPassword : _sendCode,
          ),
          SizedBox(height: 3.h),
        ],
      ),
    );
  }

  TextStyle _linkStyle(BuildContext context, {bool isEnabled = true}) {
    final theme = Theme.of(context);
    final color = isEnabled
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface.withValues(alpha: 0.45);
    return TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: color,
      decoration: isEnabled ? TextDecoration.underline : TextDecoration.none,
      decorationColor: color,
    );
  }
}
