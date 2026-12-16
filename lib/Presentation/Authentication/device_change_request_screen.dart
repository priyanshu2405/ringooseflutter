import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Services/auth_service.dart';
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

/// For someone who cannot sign in because their phone changed: sends
/// `POST /device-change-requests` so an admin can approve this phone. After
/// approval, the same sign-in works.
class DeviceChangeRequestScreen extends StatefulWidget {
  const DeviceChangeRequestScreen({
    super.key,
    this.phone = '',
    this.countryCode = 'CA',
  });

  /// Pre-filled from the Sign In screen.
  final String phone;

  /// ISO country code, e.g. `CA`.
  final String countryCode;

  @override
  State<DeviceChangeRequestScreen> createState() =>
      _DeviceChangeRequestScreenState();
}

class _DeviceChangeRequestScreenState extends State<DeviceChangeRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _phoneController = TextEditingController(text: widget.phone);
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late String _countryCode = widget.countryCode;
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final response = await AuthService.requestDeviceChange(
      phone: _phoneController.text.trim(),
      phoneCountryCode: dialCodeFor(_countryCode),
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!response.isSuccess) {
      // 422: phone, email and password don't belong to the same account,
      // or this phone is already the registered one.
      ApiErrorSheet.show(
        context,
        response,
        fields: const ['phone', 'email', 'password', 'device_udid'],
      );
      return;
    }

    // 201 (sent) or 200 (already pending): back to Sign In.
    final navigator = Navigator.of(context);
    await AppBottomSheet.show(
      context: context,
      title: 'Request Sent',
      subtitle:
          'Your device change request has been sent. Once an admin approves '
          'this phone, sign in again with your phone number and password.',
      primaryButtonText: 'Ok',
      onPrimaryPressed: () => navigator.pop(),
    );
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final fieldGap = SizedBox(height: 2.h);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: AuthScaffold(
        formKey: _formKey,
        content: [
          const AuthHeader(
            title: 'Device change Request',
            description:
                'Using a new phone? Enter your phone number, email and '
                'password, and we will send a device change request to the '
                'admin.',
          ),
          AppPhoneField(
            controller: _phoneController,
            initialCountryCode: _countryCode,
            onCountryChanged: (country) {
              if (country.code != null) _countryCode = country.code!;
            },
            validator: Validators.phone,
          ),
          fieldGap,
          AppTextField(
            label: 'Enter Email',
            hint: 'Enter Email Address',
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email,
          ),
          fieldGap,
          AppTextField(
            label: 'Enter Password',
            hint: 'Enter your Password',
            controller: _passwordController,
            isPassword: true,
            textInputAction: TextInputAction.done,
            // Existing account password, so only "required" is checked.
            validator: (value) => Validators.required(value, 'Password'),
          ),
        ],
        footer: [
          SizedBox(height: 4.h),
          AppElevatedButton(text: 'Submit', onPressed: _submit),
          SizedBox(height: 3.h),
        ],
      ),
    );
  }
}
