import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Themes/app_color.dart';
import '../../generated/assets.dart';
import '../Onboarding/Widgets/page_dots.dart';
import '../Widgets/app_elevated_button.dart';
import 'Widgets/tour_page.dart';
import 'tour_content.dart';

/// Hosts the tour pages on the red city background (ignores light/dark mode)
/// and handles swiping and the page dots. The last page shows a
/// "Go to Settings" button in place of the dots.
class TakeTourScreen extends StatefulWidget {
  const TakeTourScreen({super.key});

  @override
  State<TakeTourScreen> createState() => _TakeTourScreenState();
}

class _TakeTourScreenState extends State<TakeTourScreen> {
  final _pageController = PageController();
  int _currentIndex = 0;

  /// Built once per visit (the wording depends on whether WhatsApp is on).
  final List<TourContent> _pages = tourPages;

  bool get _isLastPage => _currentIndex == _pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: AppColor.transparent,
        systemNavigationBarColor: AppColor.primary,
      ),
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(Assets.bgIntroBg, fit: BoxFit.cover),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _pages.length,
                      onPageChanged: (index) =>
                          setState(() => _currentIndex = index),
                      itemBuilder: (_, index) =>
                          TourPage(content: _pages[index]),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 3.h),
                    child: _isLastPage
                        ? AppElevatedButton(
                            text: 'Go to Settings',
                            backgroundColor: AppColor.white,
                            textColor: AppColor.primary,
                            // The tour is opened from Settings.
                            onPressed: () => Navigator.of(context).pop(),
                          )
                        : PageDots(
                            count: _pages.length,
                            currentIndex: _currentIndex,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
