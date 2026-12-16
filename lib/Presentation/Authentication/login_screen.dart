import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Utils/validators.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_phone_field.dart';
import '../Widgets/app_text_field.dart';
import 'Widgets/auth_header.dart';
import 'Widgets/auth_prompt.dart';
import 'Widgets/auth_scaffold.dart';
import 'device_change_request_screen.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';
import '../../Data/core/api_constants.dart';
import '../../Services/auth_service.dart';
import '../../Utils/phone_number_parser.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/simple_loader.dart';
import 'verify_account_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

/// Sign in with phone number and password (`POST /login`).
class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  String _countryCode = 'CA';
  bool _rememberMe = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _push(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final (user, response) = await AuthService.login(
      phone: _phoneController.text.trim(),
      phoneCountryCode: dialCodeFor(_countryCode),
      password: _passwordController.text,
      rememberMe: _rememberMe,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (user != null) {
      // Home, or Verify Account if the email / phone is not confirmed yet.
      goAfterSignIn(Navigator.of(context), user);
      return;
    }

    if (response.code == ApiErrorCodes.deviceChangeRequired) {
      _offerDeviceChange(response.message);
      return;
    }
    // 422: wrong phone number or password (the error is under `login`).
    ApiErrorSheet.show(context, response, fields: const ['login', 'password']);
  }

  /// 409: the account belongs to another phone. Offer the Device Change
  /// Request screen, with the phone number already filled in.
  void _offerDeviceChange(String serverMessage) {
    final navigator = Navigator.of(context);
    AppBottomSheet.show(
      context: context,
      title: 'New Phone',
      subtitle:
          '${serverMessage.isEmpty ? 'This account is registered on another phone.' : serverMessage}'
          '\n\nSend a device change request so an admin can approve this '
          'phone. Then sign in again.',
      primaryButtonText: 'Continue',
      secondaryButtonText: 'Cancel',
      onSecondaryPressed: () => navigator.pop(),
      onPrimaryPressed: () {
        navigator.pop(); // Close the sheet
        _push(
          DeviceChangeRequestScreen(
            phone: _phoneController.text.trim(),
            countryCode: _countryCode,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.bodyMedium?.copyWith(fontSize: 15);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: AuthScaffold(
        formKey: _formKey,
        content: [
          const AuthHeader(title: 'Sign In', showLogo: true),
          AppPhoneField(
            controller: _phoneController,
            initialCountryCode: _countryCode,
            onCountryChanged: (country) {
              if (country.code != null) _countryCode = country.code!;
            },
            validator: Validators.phone,
          ),
          SizedBox(height: 2.h),
          AppTextField(
            label: 'Enter Password',
            hint: 'Enter your Password',
            controller: _passwordController,
            isPassword: true,
            textInputAction: TextInputAction.done,
            // Only "required" here: existing passwords may predate the rules.
            validator: (value) => Validators.required(value, 'Password'),
          ),
          SizedBox(height: 1.5.h),
          Row(
            children: [
              Checkbox(
                value: _rememberMe,
                onChanged: (value) =>
                    setState(() => _rememberMe = value ?? false),
              ),
              // Expanded/Flexible let both labels wrap instead of overflowing
              // on narrow screens or with large accessibility text.
              Expanded(child: Text('Remember me', style: textStyle)),
              Flexible(
                child: TextButton(
                  onPressed: () => _push(const ForgotPasswordScreen()),
                  child: Text(
                    'Forgot Password?',
                    textAlign: TextAlign.end,
                    style: textStyle?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
        ],
        footer: [
          AppElevatedButton(text: 'Log In', onPressed: _submit),
          SizedBox(height: 3.h),
          AuthPrompt(
            question: "Don't Have an Account?",
            actionText: 'Sign Up',
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => const SignUpScreen()),
            ),
          ),
          SizedBox(height: 3.h),
          Center(
            child: TextButton(
              onPressed: () => _push(
                DeviceChangeRequestScreen(
                  phone: _phoneController.text.trim(),
                  countryCode: _countryCode,
                ),
              ),
              child: Text(
                'Device Change Request',
                style: textStyle?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
