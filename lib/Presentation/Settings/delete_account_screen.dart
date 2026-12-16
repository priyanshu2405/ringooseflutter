import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/core/api_constants.dart';
import '../../Services/auth_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Themes/fixed_theme.dart';
import '../../Utils/validators.dart';
import '../Authentication/Widgets/auth_header.dart';
import '../Authentication/Widgets/auth_scaffold.dart';
import '../Authentication/auth_screen.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_text_field.dart';
import '../Widgets/simple_loader.dart';

/// Settings → Delete Account: explains what is removed, asks for the
/// password, confirms once more, then calls `DELETE /account`.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _isDeleting = false;

  static const List<String> _whatIsDeleted = [
    'Your account and profile',
    'Your emergency contacts',
    'Your alerts, photos and videos',
    'Your scheduled and past fake calls',
    'Your paid subscription (it will be cancelled)',
  ];

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final navigator = Navigator.of(context);
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Delete Account?',
      subtitle:
          'This permanently deletes your account and everything in it. It '
          "can't be undone.",
      primaryButtonText: 'Delete',
      secondaryButtonText: 'Cancel',
      isDarkMode: widget.isDarkMode,
      onPrimaryPressed: () => navigator.pop(true),
      onSecondaryPressed: () => navigator.pop(false),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    final response = await AuthService.deleteAccount(
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isDeleting = false);

    if (!response.isSuccess) {
      // No internet (snackbar) and 401 (sign-in) are handled by ApiFun.
      if (response.code == ApiErrorCodes.noInternet ||
          response.statusCode == 401) {
        return;
      }
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.statusCode >= 500
            ? 'Something went wrong!'
            : response.fieldError('password') ?? response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }

    // Deleted and local data cleared: start over from the sign-in entry.
    await AppBottomSheet.show(
      context: context,
      title: 'Account Deleted',
      subtitle: 'Your account and all its data have been deleted.',
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: AppBottomSheet.successShownFor,
      onPrimaryPressed: () => navigator.pop(),
    );
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isDeleting,
      child: FixedTheme(
        isDark: widget.isDarkMode,
        child: AuthScaffold(
          formKey: _formKey,
          content: [
            const AuthHeader(
              title: 'Delete Account',
              description:
                  'Deleting your account is permanent. Enter your password '
                  'to confirm.',
            ),
            const _DeletionWarning(items: _whatIsDeleted),
            SizedBox(height: 3.h),
            AppTextField(
              label: 'Enter Password',
              hint: 'Enter your Password',
              controller: _passwordController,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: (value) => Validators.required(value, 'Password'),
            ),
          ],
          footer: [
            SizedBox(height: 4.h),
            AppElevatedButton(text: 'Delete My Account', onPressed: _submit),
            SizedBox(height: 3.h),
          ],
        ),
      ),
    );
  }
}

/// Red-tinted box listing everything that is deleted with the account.
class _DeletionWarning extends StatelessWidget {
  const _DeletionWarning({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: AppColor.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColor.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColor.primary,
                size: 22,
              ),
              SizedBox(width: 2.w),
              Text(
                'This will permanently delete:',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColor.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: 1.2.h),
          for (final item in items)
            Padding(
              padding: EdgeInsets.only(bottom: 0.8.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: TextStyle(fontSize: 14, color: textColor)),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(height: 0.5.h),
          Text(
            "This can't be undone.",
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
