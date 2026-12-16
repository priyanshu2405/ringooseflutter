import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_elevated_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Services/user_service.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';

/// Screen for editing custom emergency message with character counter.
class CustomMessageScreen extends StatefulWidget {
  const CustomMessageScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<CustomMessageScreen> createState() => _CustomMessageScreenState();
}

class _CustomMessageScreenState extends State<CustomMessageScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _messageController = TextEditingController();

  static const int _maxChars = 160;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Show the saved message (`sos_message` from the profile kept by GET /
    // PATCH /me). Not HiveService.customMessage, which falls back to the
    // built-in default text when none is saved.
    _messageController.text = HiveService.userProfile?.sosMessage ?? '';
    _messageController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _saveMessage() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final message = _messageController.text.trim();
    setState(() => _isSaving = true);
    final (user, response) = await UserService.updateSosMessage(message);
    // Also kept locally for the emergency report.
    if (user != null) {
      await HiveService.setCustomMessage(user.sosMessage ?? message);
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (user == null) {
      // No internet is already shown as a snackbar by ApiFun.
      if (response.code == ApiErrorCodes.noInternet) return;
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.fieldError('sos_message') ?? response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }

    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: 'Custom message added successfully',
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: AppBottomSheet.successShownFor,
      onPrimaryPressed: () {
        Navigator.pop(context); // Close bottom sheet
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = widget.isDarkMode ? AppColor.white : AppColor.black;
    final hintColor = widget.isDarkMode
        ? AppColor.darkTextSecondary
        : const Color(0xFFAFAFAF);
    final borderColor = widget.isDarkMode
        ? AppColor.darkBorder
        : AppColor.lightBorder;
    final surfaceColor = widget.isDarkMode
        ? AppColor.darkSurface
        : AppColor.white;
    final subtextColor = widget.isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

    final charLength = _messageController.text.length;

    return LoadingOverlay(
      isLoading: _isSaving,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button header
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      icon: Icon(
                        Icons.arrow_back_ios_new,
                        color: textColor,
                        size: 5.w,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),

                  SizedBox(height: 1.5.h),

                  // Title: Custom Message
                  Text(
                    'Custom Message',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColor.primary,
                    ),
                  ),
                  SizedBox(height: 1.5.h),

                  // Description
                  Text(
                    'This message will be sent along with pictures or video clips and location details when a user answers a fake call',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: subtextColor,
                      height: 1.4,
                    ),
                  ),

                  SizedBox(height: 3.h),

                  // Large Custom Message Container Box
                  Container(
                    width: double.infinity,
                    height: 28.h,
                    padding: EdgeInsets.symmetric(
                      horizontal: 4.w,
                      vertical: 2.h,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _messageController,
                            maxLength: _maxChars,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(_maxChars),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter a message';
                              }
                              return null;
                            },
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14,
                              color: textColor,
                            ),
                            cursorColor: AppColor.primary,
                            decoration: InputDecoration(
                              // The box around it has the screen's colour.
                              // The app theme's white field fill would
                              // hide the white text in dark mode.
                              filled: false,
                              hintText: 'Type your message',
                              hintStyle: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 14,
                                color: hintColor,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              counterText:
                                  '', // Hide default counter text below field
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        // Custom Bottom Right Character Counter (e.g. 0/160)
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Text(
                            '$charLength/$_maxChars',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: textColor.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 2.h),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
            child: AppElevatedButton(text: 'Save', onPressed: _saveMessage),
          ),
        ),
      ),
    );
  }
}
