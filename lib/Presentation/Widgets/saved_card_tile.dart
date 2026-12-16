import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/models/payment_method_model.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';

/// The saved card, masked: brand badge, "•••• •••• •••• 4242" and expiry.
class SavedCardTile extends StatelessWidget {
  const SavedCardTile({
    super.key,
    required this.card,
    required this.isDarkMode,
    this.caption,
  });

  final PaymentMethodModel card;
  final bool isDarkMode;

  /// Optional note under the number, e.g. "Used for automatic renewal".
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;
    final borderColor = isDarkMode ? AppColor.darkBorder : AppColor.lightBorder;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.8.h),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColor.darkSurface : AppColor.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // Brand badge
          Container(
            padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 0.6.h),
            decoration: BoxDecoration(
              color: AppColor.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              PaymentMethodModel.brandLabel(card.brand).toUpperCase(),
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColor.primary,
                letterSpacing: 0.5,
              ),
            ),
          ),
          SizedBox(width: 4.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '••••  ••••  ••••  ${card.last4}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                if (card.expiry.isNotEmpty || caption != null) ...[
                  SizedBox(height: 0.4.h),
                  Text(
                    [
                      if (card.expiry.isNotEmpty) 'Expires ${card.expiry}',
                      ?caption,
                    ].join(' · '),
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      color: subtextColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
