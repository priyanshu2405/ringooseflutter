import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/core/api_constants.dart';
import '../../Services/auth_service.dart';
import '../../Themes/fixed_theme.dart';
import '../../Utils/validators.dart';
import '../Authentication/Widgets/auth_header.dart';
import '../Authentication/Widgets/auth_scaffold.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_text_field.dart';
import '../Widgets/simple_loader.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordKey = GlobalKey<FormFieldState<String>>();
  bool _isSaving = false;

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  /// Re-check "Confirm New Password" when the new password changes, but only
  /// once the user has typed something there.
  void _onNewPasswordChanged(String _) {
    final confirmField = _confirmPasswordKey.currentState;
    if (confirmField != null && (confirmField.value ?? '').isNotEmpty) {
      confirmField.validate();
    }
  }

  /// The API rejects a new password equal to the old one, so catch it here.
  String? _validateNewPassword(String? value) {
    final error = Validators.newPassword(value);
    if (error != null) return error;
    if (value == _oldPasswordController.text) {
      return 'New password must be different from the old password';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final response = await AuthService.changePassword(
      currentPassword: _oldPasswordController.text,
      newPassword: _newPasswordController.text,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!response.isSuccess) {
      // No internet is already shown as a snackbar by ApiFun.
      if (response.code == ApiErrorCodes.noInternet) return;
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle:
            response.fieldError('current_password') ??
            response.fieldError('password') ??
            response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }

    final navigator = Navigator.of(context);
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: 'Your password has been changed successfully',
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: AppBottomSheet.successShownFor,
      onPrimaryPressed: () {
        navigator.pop(); // Close the bottom sheet
        navigator.pop(); // Back to Settings
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final fieldGap = SizedBox(height: 2.h);

    return LoadingOverlay(
      isLoading: _isSaving,
      child: FixedTheme(
        isDark: widget.isDarkMode,
        child: AuthScaffold(
          formKey: _formKey,
          content: [
            const AuthHeader(title: 'Change Password'),
            AppTextField(
              label: 'Enter Old Password',
              hint: 'Enter Old Password',
              controller: _oldPasswordController,
              isPassword: true,
              validator: (value) => Validators.required(value, 'Old password'),
            ),
            fieldGap,
            AppTextField(
              label: 'Enter New Password',
              hint: 'Enter New Password',
              controller: _newPasswordController,
              isPassword: true,
              validator: _validateNewPassword,
              onChanged: _onNewPasswordChanged,
            ),
            fieldGap,
            AppTextField(
              label: 'Confirm New Password',
              hint: 'Confirm New Password',
              fieldKey: _confirmPasswordKey,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: (value) => Validators.confirmPassword(
                value,
                _newPasswordController.text,
              ),
            ),
          ],
          footer: [
            SizedBox(height: 4.h),
            AppElevatedButton(text: 'Save', onPressed: _submit),
            SizedBox(height: 3.h),
          ],
        ),
      ),
    );
  }
}
