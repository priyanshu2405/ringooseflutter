import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Constants/form_options.dart';
import '../../Utils/validators.dart';
import '../Widgets/app_dropdown_field.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_phone_field.dart';
import '../Widgets/app_text_field.dart';
import 'Widgets/auth_header.dart';
import 'Widgets/auth_prompt.dart';
import 'Widgets/auth_scaffold.dart';
import 'Widgets/guardian_consent.dart';
import 'Widgets/terms_agreement.dart';
import 'login_screen.dart';
import '../../Services/auth_service.dart';
import '../../Utils/phone_number_parser.dart';
import '../../Utils/hive_service.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/contact_notice_sheet.dart';
import '../Widgets/simple_loader.dart';
import 'verify_account_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

/// Create an account (`POST /register`), then confirm email and phone on
/// the Verify Account screen.
class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordKey = GlobalKey<FormFieldState<String>>();
  String _countryCode = 'CA';
  String? _ageGroup;
  String? _gender;
  bool _isLoading = false;

  /// Mirrors the Terms checkbox, for the toast when it is left unticked.
  bool _termsAccepted = false;

  bool get _needsGuardianConsent => _ageGroup == FormOptions.ageGroupMinor;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Re-check "Confirm Password" when the password changes, but only once
  /// the user has typed something there.
  void _onPasswordChanged(String _) {
    final confirmField = _confirmPasswordKey.currentState;
    if (confirmField != null && (confirmField.value ?? '').isNotEmpty) {
      confirmField.validate();
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    // Also checks Terms and, for under-18s, guardian consent are ticked.
    final isValid = _formKey.currentState!.validate();
    if (!_termsAccepted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(TermsAgreement.errorText),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
    if (!isValid) return;

    // Tell your contacts they'll hear from Ringaroos; Ringaroos isn't
    // responsible for their response. Sent with the registration.
    await ContactNoticeSheet.show(context);
    if (!mounted) return;

    setState(() => _isLoading = true);
    final (user, response) = await AuthService.register(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      ageGroup: _ageGroup!,
      // Sent as chosen, lowercased (the API example uses `female`).
      gender: _gender!.toLowerCase(),
      phone: _phoneController.text.trim(),
      phoneCountryCode: dialCodeFor(_countryCode),
      country: _countryCode,
      email: _emailController.text.trim(),
      password: _passwordController.text,
      termsAccepted: true,
      contactNoticeAccepted: true,
      guardianConsent: _needsGuardianConsent ? true : null,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (user != null) await HiveService.setContactNoticeAccepted(true);
    if (!mounted) return;

    if (user == null) {
      // 422: e.g. email, phone or this phone's device already used.
      ApiErrorSheet.show(
        context,
        response,
        fields: const [
          'first_name',
          'last_name',
          'age_group',
          'gender',
          'phone',
          'email',
          'password',
          'device_udid',
          'guardian_consent',
          'terms_accepted',
        ],
      );
      return;
    }

    // Signed in: confirm email and phone next (or Home if not required).
    goAfterSignIn(Navigator.of(context), user);
  }

  @override
  Widget build(BuildContext context) {
    final fieldGap = SizedBox(height: 2.h);

    return LoadingOverlay(
      isLoading: _isLoading,
      child: AuthScaffold(
        formKey: _formKey,
        content: [
          const AuthHeader(title: 'Create Account', showLogo: true),
          AppTextField(
            label: 'First Name',
            hint: 'Enter First Name',
            controller: _firstNameController,
            keyboardType: TextInputType.name,
            validator: (value) => Validators.name(value, 'First name'),
          ),
          fieldGap,
          AppTextField(
            label: 'Last Name',
            hint: 'Enter Last Name',
            controller: _lastNameController,
            keyboardType: TextInputType.name,
            validator: (value) => Validators.name(value, 'Last name'),
          ),
          fieldGap,
          AppDropdownField<String>(
            label: 'Your Age Group',
            hint: 'Select Age Group',
            items: FormOptions.ageGroups,
            itemLabel: FormOptions.ageGroupLabel,
            value: _ageGroup,
            onChanged: (value) => setState(() => _ageGroup = value),
            validator: (value) => Validators.selection(value, 'age group'),
          ),
          if (_needsGuardianConsent) ...[
            SizedBox(height: 1.h),
            const GuardianConsent(),
          ],
          fieldGap,
          AppDropdownField<String>(
            label: 'Enter your Gender',
            hint: 'Gender',
            items: FormOptions.genders,
            value: _gender,
            onChanged: (value) => setState(() => _gender = value),
            validator: (value) => Validators.selection(value, 'gender'),
          ),
          fieldGap,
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
            validator: Validators.newPassword,
            onChanged: _onPasswordChanged,
          ),
          fieldGap,
          AppTextField(
            label: 'Enter Confirm Password',
            hint: 'Enter your Confirm Password',
            fieldKey: _confirmPasswordKey,
            isPassword: true,
            textInputAction: TextInputAction.done,
            validator: (value) =>
                Validators.confirmPassword(value, _passwordController.text),
          ),
          SizedBox(height: 4.h),
        ],
        footer: [
          AppElevatedButton(text: 'Sign Up', onPressed: _submit),
          SizedBox(height: 2.5.h),
          TermsAgreement(onChanged: (value) => _termsAccepted = value),
          SizedBox(height: 4.h),
          AuthPrompt(
            question: 'Already have account?',
            actionText: 'Log In',
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
