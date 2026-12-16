import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/models/payment_method_model.dart';
import '../../Data/models/plans_response.dart';
import '../../Services/payment_method_service.dart';
import '../../Services/square_checkout_service.dart';
import '../../Services/subscription_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_outlined_button.dart';
import '../Widgets/saved_card_tile.dart';
import '../Widgets/simple_loader.dart';

/// "Payment Method": the one card kept with Square for automatic renewal.
/// Add / update it through Square's card form (`POST /payment-methods`) or
/// remove it (`DELETE /payment-methods/card`, which turns renewal off).
/// Also the "update card" screen after a failed renewal.
class PaymentMethodScreen extends StatefulWidget {
  const PaymentMethodScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen> {
  bool _isLoading = true;
  PaymentMethodModel? _card;

  /// Square settings (from `GET /plans`) to open the card form.
  PaymentsConfig? _payments;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final cardCall = PaymentMethodService.fetchCard();
    final plansCall = SubscriptionService.fetchPlans();
    final (card, cardResponse) = await cardCall;
    final (plans, _) = await plansCall;
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _card = card;
      _payments = plans?.payments ?? _payments;
    });
    if (!cardResponse.isSuccess) {
      ApiErrorSheet.show(context, cardResponse, isDarkMode: widget.isDarkMode);
    }
  }

  Future<void> _addOrUpdateCard() async {
    final payments = _payments;
    if (payments == null || !payments.canPay) {
      _showMessage(
        'Card payments are not available right now. Please try again later.',
      );
      return;
    }
    final result = await SquareCheckoutService.saveCard(
      payments: payments,
      onCardReady: () {
        if (mounted) setState(() => _isLoading = true);
      },
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result.cancelled) return;
    _showMessage(result.message, success: result.success);
    if (result.success) await _load();
  }

  Future<void> _confirmRemove() async {
    final navigator = Navigator.of(context);
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Remove Card',
      subtitle:
          'Removing your card turns off automatic renewal. Your plan will keep '
          'working until it expires. Are you sure?',
      primaryButtonText: 'Remove',
      secondaryButtonText: 'Cancel',
      isDarkMode: widget.isDarkMode,
      onPrimaryPressed: () => navigator.pop(true),
      onSecondaryPressed: () => navigator.pop(false),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    final response = await PaymentMethodService.removeCard();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!response.isSuccess) {
      ApiErrorSheet.show(context, response, isDarkMode: widget.isDarkMode);
      return;
    }
    _showMessage(
      response.message.isEmpty
          ? 'Your card has been removed and automatic renewal is off.'
          : response.message,
      success: true,
    );
    await _load();
  }

  /// [success]: closes by itself after [AppBottomSheet.successShownFor].
  void _showMessage(String message, {bool success = false}) {
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      autoCloseAfter: success ? AppBottomSheet.successShownFor : null,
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
    final card = _card;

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
                Text(
                  'Payment Method',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),
                SizedBox(height: 1.5.h),
                Text(
                  'This card is kept securely with Square and charged for '
                  'automatic renewal. We will notify you before each charge.',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    height: 1.4,
                    color: subtextColor,
                  ),
                ),
                SizedBox(height: 3.h),
                if (card != null)
                  SavedCardTile(card: card, isDarkMode: isDarkMode)
                else if (!_isLoading)
                  Text(
                    'No card saved.',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 15,
                      color: textColor,
                    ),
                  ),
                SizedBox(height: 4.h),
                AppElevatedButton(
                  text: card == null ? 'Add Card' : 'Update Card',
                  onPressed: _addOrUpdateCard,
                ),
                if (card != null) ...[
                  SizedBox(height: 2.h),
                  SizedBox(
                    width: double.infinity,
                    child: AppOutlinedButton(
                      text: 'Remove Card',
                      textColor: AppColor.primary,
                      borderColor: AppColor.primary,
                      onPressed: _confirmRemove,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
