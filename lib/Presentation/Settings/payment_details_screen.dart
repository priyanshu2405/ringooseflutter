import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/models/payment_method_model.dart';
import '../../Data/models/plans_response.dart';
import '../../Services/payment_method_service.dart';
import '../../Services/square_checkout_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/saved_card_tile.dart';
import '../Widgets/simple_loader.dart';
import '../WebView/web_view_screen.dart';
import 'payment_method_screen.dart';
import '../../Constants/app_urls.dart';

/// "Payment Details" (screen 34): amount, the saved card, the auto-renew
/// choice with its notice, and Pay Now. The card itself is entered in
/// Square's own secure form, which opens on Pay Now (the app never sees the
/// card number). Pops with `true` once the plan is bought.
class PaymentDetailsScreen extends StatefulWidget {
  const PaymentDetailsScreen({
    super.key,
    required this.plan,
    required this.payments,
    this.isDarkMode = false,
  });

  final PlanModel plan;
  final PaymentsConfig payments;
  final bool isDarkMode;

  @override
  State<PaymentDetailsScreen> createState() => _PaymentDetailsScreenState();
}

class _PaymentDetailsScreenState extends State<PaymentDetailsScreen> {
  bool _isLoading = true;
  PaymentMethodModel? _savedCard;

  /// Sent as `auto_renew`; unticked = charged once, card not kept.
  bool _autoRenew = true;

  @override
  void initState() {
    super.initState();
    _loadSavedCard();
  }

  Future<void> _loadSavedCard() async {
    final (card, _) = await PaymentMethodService.fetchCard();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _savedCard = card;
    });
  }

  Future<void> _payNow() async {
    if (!widget.payments.canPay) {
      _showMessage(
        'Card payments are not available right now. Please try again later.',
      );
      return;
    }

    // Square's form closes once the card is verified; the loader covers the
    // server charging it.
    final result = await SquareCheckoutService.buyPlan(
      payments: widget.payments,
      plan: widget.plan,
      autoRenew: _autoRenew,
      onCardReady: () {
        if (mounted) setState(() => _isLoading = true);
      },
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result.cancelled) return;

    if (!result.success) {
      _showMessage(result.message);
      return;
    }

    final navigator = Navigator.of(context);
    if (result.cardNotSaved) {
      // Paid, but the card wasn't kept, so the plan won't renew by itself
      // (the server's message says so).
      final addCard = await AppBottomSheet.show<bool>(
        context: context,
        title: 'Payment Successful',
        subtitle:
            '${result.message}\n\nYour ${widget.plan.name} is now active. Add '
            'a card to renew it automatically.',
        primaryButtonText: 'Add Card',
        secondaryButtonText: 'Later',
        isDarkMode: widget.isDarkMode,
        onPrimaryPressed: () => navigator.pop(true),
        onSecondaryPressed: () => navigator.pop(false),
      );
      if (addCard == true && mounted) {
        await navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PaymentMethodScreen(isDarkMode: widget.isDarkMode),
          ),
        );
      }
      if (mounted) navigator.pop(true);
      return;
    }

    await AppBottomSheet.show(
      context: context,
      title: 'Payment Successful',
      subtitle: '${result.message}\n\nYour ${widget.plan.name} is now active.',
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: AppBottomSheet.successShownFor,
      onPrimaryPressed: () => navigator.pop(),
    );
    if (mounted) navigator.pop(true);
  }

  void _showMessage(String message) {
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = widget.isDarkMode;
    final bgColor = isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = isDarkMode ? AppColor.white : AppColor.black;
    final subtextColor = isDarkMode
        ? AppColor.darkTextSecondary
        : AppColor.lightTextSecondary;
    final dividerColor = isDarkMode
        ? AppColor.darkBorder
        : AppColor.lightBorder;
    final plan = widget.plan;
    final savedCard = _savedCard;

    TextStyle sectionStyle() => TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: textColor,
    );

    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button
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

                // Title
                Text(
                  'Payment Details',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),
                SizedBox(height: 2.5.h),

                // Amount to Pay
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Amount to Pay',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 15,
                          color: textColor,
                        ),
                      ),
                    ),
                    Text(
                      widget.payments.chargeFor(plan),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 0.5.h),
                Text(
                  '${plan.name} · ${plan.durationLabel}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    color: subtextColor,
                  ),
                ),
                SizedBox(height: 2.h),
                Divider(color: dividerColor, thickness: 1),
                SizedBox(height: 2.h),

                // Saved card (kept with Square for renewals)
                if (savedCard != null) ...[
                  Text('Saved Card', style: sectionStyle()),
                  SizedBox(height: 1.5.h),
                  SavedCardTile(
                    card: savedCard,
                    isDarkMode: isDarkMode,
                    caption: 'Used for automatic renewal',
                  ),
                  SizedBox(height: 2.h),
                  Divider(color: dividerColor, thickness: 1),
                  SizedBox(height: 2.h),
                ],

                // Card details: entered in Square's secure form
                Text('Card Details', style: sectionStyle()),
                SizedBox(height: 1.5.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: 4.w,
                    vertical: 1.8.h,
                  ),
                  decoration: BoxDecoration(
                    color: isDarkMode ? AppColor.darkSurface : AppColor.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: dividerColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: AppColor.primary,
                        size: 22,
                      ),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Text(
                          "After you tap Pay Now, enter your card in Square's "
                          'secure payment form. Your card number goes to '
                          'Square only and is never stored on this phone.',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 13,
                            height: 1.4,
                            color: subtextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 2.h),

                // Auto-renew choice (`auto_renew`)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _autoRenew = !_autoRenew),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: _autoRenew,
                        onChanged: (value) =>
                            setState(() => _autoRenew = value ?? false),
                        visualDensity: VisualDensity.compact,
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(top: 1.2.h),
                          child: Text(
                            'Securely save my card for future use and renew '
                            'automatically.',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14,
                              color: textColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 1.h),

                // Renewal notice, shown before the pay button (guide)
                Text(
                  _autoRenew
                      ? 'Renews every ${plan.renewalPeriod} until you cancel. '
                            'We will notify you before each charge.'
                      : 'You will be charged once. Your plan will not renew '
                            'and your card will not be saved.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    height: 1.4,
                    color: subtextColor,
                  ),
                ),
                SizedBox(height: 3.h),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PaymentTerms(isDarkMode: isDarkMode),
                SizedBox(height: 1.5.h),
                AppElevatedButton(text: 'Pay Now', onPressed: _payNow),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "By tapping Pay Now, you agree to … Terms of Use and Privacy Policy",
/// with both links opening in the in-app web view (addresses from
/// `GET /links`).
class _PaymentTerms extends StatelessWidget {
  const _PaymentTerms({required this.isDarkMode});

  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 12.5,
      height: 1.4,
      color: isDarkMode
          ? AppColor.darkTextSecondary
          : AppColor.lightTextSecondary,
    );
    final linkStyle = textStyle.copyWith(
      color: AppColor.primary,
      fontWeight: FontWeight.w500,
      decoration: TextDecoration.underline,
      decorationColor: AppColor.primary,
    );

    Widget link(String label, String url) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => WebViewScreen.open(context, label, url),
      child: Text(label, style: linkStyle),
    );

    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        Text(
          'By tapping Pay Now, you agree to © Ringaroos Inc. ',
          textAlign: TextAlign.center,
          style: textStyle,
        ),
        link('Terms of Use', AppUrls.termsOfUse),
        Text(' and ', style: textStyle),
        link('Privacy Policy', AppUrls.privacyPolicy),
        Text('.', style: textStyle),
      ],
    );
  }
}
