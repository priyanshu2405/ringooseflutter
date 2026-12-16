import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_text_field.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_elevated_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Data/core/api_constants.dart';
import 'package:app_flutter_ringaroos/Services/user_service.dart';
import 'package:app_flutter_ringaroos/Utils/hive_service.dart';
import 'package:app_flutter_ringaroos/Utils/validators.dart';

/// Screen allowing the user to set/update the Fake Caller's Name.
class FakeCallerNameScreen extends StatefulWidget {
  const FakeCallerNameScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<FakeCallerNameScreen> createState() => _FakeCallerNameScreenState();
}

class _FakeCallerNameScreenState extends State<FakeCallerNameScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: HiveService.fakeCallerName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    setState(() => _isSaving = true);
    final (user, response) = await UserService.updateFakeCallerName(name);
    // Also kept locally: the fake call reads the name from Hive.
    if (user != null) {
      await HiveService.setFakeCallerName(user.fakeCallerName ?? name);
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (user == null) {
      // No internet is already shown as a snackbar by ApiFun.
      if (response.code == ApiErrorCodes.noInternet) return;
      AppBottomSheet.show(
        context: context,
        title: 'Message',
        subtitle: response.fieldError('fake_caller_name') ?? response.message,
        primaryButtonText: 'Ok',
        isDarkMode: widget.isDarkMode,
      );
      return;
    }

    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: 'Fake caller name added successfully',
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
    final subtextColor = widget.isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;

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

                  // Red Title: Fake Caller’s Name
                  Text(
                    "Fake Caller’s Name",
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
                    'When a fake call is answered, your contacts are automatically sent three pictures or a short video clip of your surroundings, your precise location/approximate location details, and your pre-written messages',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: subtextColor,
                      height: 1.4,
                    ),
                  ),

                  SizedBox(height: 3.h),

                  // Full Name field
                  AppTextField(
                    label: 'Full Name',
                    hint: 'Enter Full name',
                    controller: _nameController,
                    keyboardType: TextInputType.name,
                    textInputAction: TextInputAction.done,
                    validator: Validators.fakeCallerName,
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
            child: AppElevatedButton(text: 'Save', onPressed: _saveName),
          ),
        ),
      ),
    );
  }
}
