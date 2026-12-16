import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Themes/app_color.dart';
import '../../generated/assets.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_logo.dart';
import '../Widgets/app_outlined_button.dart';
import 'Widgets/auth_footer.dart';
import 'login_screen.dart';
import 'sign_up_screen.dart';

/// Entry point after onboarding: choose Create Account or Log In.
/// Always uses the red city background, regardless of light/dark mode.
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  void _push(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: AppColor.transparent,
      ),
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(Assets.bgAuthBg, fit: BoxFit.cover),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.5.w),
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    const AppLogo(color: AppColor.white, widthPercent: 75),
                    const Spacer(flex: 3),
                    AppElevatedButton(
                      text: 'Create Account',
                      backgroundColor: AppColor.white,
                      textColor: AppColor.primary,
                      onPressed: () => _push(context, const SignUpScreen()),
                    ),
                    SizedBox(height: 2.5.h),
                    AppOutlinedButton(
                      text: 'Log In',
                      textColor: AppColor.white,
                      borderColor: AppColor.white,
                      onPressed: () => _push(context, const LoginScreen()),
                    ),
                    const Spacer(flex: 4),
                    const AuthFooter(),
                    SizedBox(height: 9.h),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
