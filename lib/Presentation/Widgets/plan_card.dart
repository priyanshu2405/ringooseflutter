import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../generated/assets.dart';
import 'app_elevated_button.dart';

/// A plan card: red header with the kangaroo watermark, big price, period,
/// bullet points and, at the bottom, either a centered button
/// ([buttonText] + [onPressed]) or a custom [footer]. The free trial card
/// ([isTrial]) is white with a pointer under the header.
///
/// Used by "Choose your plan" and "Your Paid plan".
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.title,
    required this.price,
    required this.period,
    required this.features,
    required this.isDarkMode,
    this.buttonText,
    this.onPressed,
    this.footer,
    this.isTrial = false,
    this.savingsPercent,
  });

  final String title;
  final String price;
  final String period;
  final List<String> features;
  final bool isDarkMode;
  final String? buttonText;
  final VoidCallback? onPressed;

  /// Shown instead of the button, e.g. "Active until …".
  final Widget? footer;
  final bool isTrial;

  /// "SAVE 18%" at the top of the card (Six-Month / Yearly).
  final int? savingsPercent;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : const Color(0xFF4B5563);
    final cardBgColor = isDarkMode
        ? AppColor.darkSurface
        : (isTrial ? AppColor.white : const Color(0xFFE8EEF5));
    final cardBorderColor = isDarkMode
        ? AppColor.darkBorder
        : (isTrial ? const Color(0xFFF1E1E3) : const Color(0xFFCAD4E0));

    return Container(
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Top Red Header Bar with Kangaroo Watermark
              Container(
                width: double.infinity,
                color: AppColor.primary,
                child: Stack(
                  children: [
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 2.2.h),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColor.white,
                                letterSpacing: 1.2,
                              ),
                            ),
                            if (savingsPercent != null) ...[
                              SizedBox(height: 1.h),
                              _SavingsBadge(percent: savingsPercent!),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 4.w,
                      top: 1.7.h,
                      child: Image.asset(
                        Assets.icPngKangaroo,
                        width: 13.w,
                        color: AppColor.white.withValues(alpha: 0.35),
                      ),
                    ),
                  ],
                ),
              ),

              // Pointer under the header (free trial design)
              if (isTrial)
                ClipPath(
                  clipper: _DownTriangleClipper(),
                  child: Container(
                    width: 5.w,
                    height: 1.2.h,
                    color: AppColor.primary,
                  ),
                ),

              // Card Content Body
              Padding(
                padding: EdgeInsets.fromLTRB(
                  5.w,
                  isTrial ? 1.h : 5.w,
                  5.w,
                  5.w,
                ),
                child: Column(
                  children: [
                    SizedBox(height: 1.h),

                    // Large Price Text
                    Text(
                      price,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: isTrial ? 40 : 30,
                        fontWeight: FontWeight.bold,
                        color: AppColor.primary,
                      ),
                    ),

                    SizedBox(height: 0.5.h),

                    // Billing Period / trial length
                    Text(
                      period,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontWeight: isTrial ? FontWeight.w600 : FontWeight.w400,
                        color: isTrial ? textColor : subtextColor,
                      ),
                    ),

                    SizedBox(height: 3.5.h),

                    // Feature Bullet List
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: features.map((feature) {
                        return Padding(
                          padding: EdgeInsets.only(bottom: 1.6.h),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  feature,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: textColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),

                    SizedBox(height: 3.h),

                    // Single centered action button, or the custom footer
                    if (footer != null)
                      footer!
                    else if (buttonText != null)
                      Center(
                        child: SizedBox(
                          width: 60.w,
                          child: AppElevatedButton(
                            text: buttonText!,
                            onPressed: onPressed,
                          ),
                        ),
                      ),

                    SizedBox(height: 1.h),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Downward-pointing triangle, for the pointer under the trial card header.
class _DownTriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width / 2, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// White pill in the red header: "SAVE 18%".
class _SavingsBadge extends StatelessWidget {
  const _SavingsBadge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 0.6.h),
      decoration: BoxDecoration(
        color: AppColor.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        'SAVE $percent%',
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppColor.primary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
