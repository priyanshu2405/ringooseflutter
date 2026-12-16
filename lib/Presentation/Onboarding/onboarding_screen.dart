import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Themes/app_color.dart';
import '../../Utils/hive_service.dart';
import '../Authentication/auth_screen.dart';
import 'Widgets/onboarding_nav_bar.dart';
import 'Widgets/onboarding_page.dart';
import 'Widgets/page_dots.dart';
import 'onboarding_content.dart';

/// Hosts the onboarding pages on a fixed red gradient (ignores light/dark
/// mode) and handles paging, the nav buttons and the page dots.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pageDuration = Duration(milliseconds: 350);

  final _pageController = PageController();
  int _currentIndex = 0;

  bool get _isLastPage => _currentIndex == onboardingPages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToNext() => _pageController.nextPage(
    duration: _pageDuration,
    curve: Curves.easeInOut,
  );

  void _goToPrevious() => _pageController.previousPage(
    duration: _pageDuration,
    curve: Curves.easeInOut,
  );

  Future<void> _skipOnboarding() async {
    await HiveService.setHasSkippedOnboarding(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: AppColor.transparent,
        systemNavigationBarColor: AppColor.primary,
      ),
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColor.primaryGradient),
          child: SafeArea(
            child: Column(
              children: [
                // Align(
                //   alignment: Alignment.topRight,
                //   child: Padding(
                //     padding: EdgeInsets.only(right: 4.w, top: 1.h),
                //     child: TextButton(
                //       onPressed: _skipOnboarding,
                //       style: TextButton.styleFrom(
                //         foregroundColor: AppColor.white,
                //       ),
                //       child: Text(
                //         'Skip',
                //         style: TextStyle(
                //           fontSize: 14,
                //           fontWeight: FontWeight.w500,
                //         ),
                //       ),
                //     ),
                //   ),
                // ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: onboardingPages.length,
                    onPageChanged: (index) =>
                        setState(() => _currentIndex = index),
                    itemBuilder: (_, index) =>
                        OnboardingPage(content: onboardingPages[index]),
                  ),
                ),
                OnboardingNavBar(
                  actionLabel: _isLastPage ? 'Skip' : 'Next',
                  onAction: _isLastPage ? _skipOnboarding : _goToNext,
                  onBack: _currentIndex > 0 ? _goToPrevious : null,
                ),
                SizedBox(height: 3.h),
                PageDots(
                  count: onboardingPages.length,
                  currentIndex: _currentIndex,
                ),
                SizedBox(height: 3.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
