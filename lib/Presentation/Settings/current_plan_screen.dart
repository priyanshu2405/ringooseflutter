import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/models/payment_method_model.dart';
import '../../Data/models/user_model.dart';
import '../../Services/subscription_service.dart';
import '../../Services/user_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/date_formatter.dart';
import '../../Utils/hive_service.dart';
import 'payment_method_screen.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_bottom_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/app_outlined_button.dart';
import '../Widgets/simple_loader.dart';

/// "Your current Plan": type, what is left to send, and the expiry or next
/// renewal (amount, card) from `GET /subscription`. A plan that renews has a
/// Cancel Subscription button (`POST /subscription/cancel`; the plan keeps
/// working until it expires). Manage Card opens the saved card (view, update,
/// remove).
class CurrentPlanScreen extends StatefulWidget {
  const CurrentPlanScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<CurrentPlanScreen> createState() => _CurrentPlanScreenState();
}

class _CurrentPlanScreenState extends State<CurrentPlanScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  UserSubscription? _subscription;

  /// The last automatic renewal failed (`renewal_attempts` > 0).
  bool _renewalFailed = HiveService.userProfile?.renewalFailed ?? false;

  @override
  void initState() {
    super.initState();
    _loadSubscription();
  }

  /// `GET /subscription`, plus `GET /me` for `renewal_attempts` (which also
  /// refreshes the saved plan).
  Future<void> _loadSubscription() async {
    setState(() => _isLoading = true);
    final meCall = UserService.fetchMe();
    final (subscription, response) =
        await SubscriptionService.fetchSubscription();
    final (user, _) = await meCall;
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadFailed = subscription == null;
      if (subscription != null) _subscription = subscription;
      _renewalFailed =
          (user ?? HiveService.userProfile)?.renewalFailed ?? false;
    });
    if (subscription == null) ApiErrorSheet.show(context, response);
  }

  /// Payment Method screen (Manage Card / Update Card); saving a new card
  /// resets the failed renewals.
  Future<void> _openUpdateCard() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentMethodScreen(isDarkMode: widget.isDarkMode),
      ),
    );
    if (mounted) await _loadSubscription();
  }

  /// The expiry shown to the user: the trial's end on a trial, else the
  /// plan's.
  DateTime? get _expiresAt {
    final subscription = _subscription;
    if (subscription == null) return null;
    return subscription.isTrial
        ? subscription.trialEndsAt ?? subscription.expiresAt
        : subscription.expiresAt;
  }

  String get _expiryText {
    final expiresAt = _expiresAt;
    return expiresAt == null ? '—' : DateFormatter.date(expiresAt);
  }

  /// Asks first, then `POST /subscription/cancel`: renewal stops and the plan
  /// keeps working until it expires. 409 `no_subscription`: nothing renews
  /// any more, so the screen is just refreshed.
  Future<void> _cancelSubscription() async {
    final navigator = Navigator.of(context);
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      title: 'Cancel Subscription',
      subtitle:
          'Your plan will stop renewing. You can keep using it until '
          '$_expiryText. Are you sure you want to cancel?',
      secondaryButtonText: 'Keep Plan',
      primaryButtonText: 'Cancel Plan',
      isDarkMode: widget.isDarkMode,
      onPrimaryPressed: () => navigator.pop(true),
      onSecondaryPressed: () => navigator.pop(false),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    final response = await SubscriptionService.cancelSubscription();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!response.isSuccess && response.statusCode != 409) {
      ApiErrorSheet.show(context, response, isDarkMode: widget.isDarkMode);
      return;
    }

    await _loadSubscription(); // Also refreshes the saved plan.
    if (!mounted || !response.isSuccess) return;
    _showMessage(
      'Your subscription is cancelled. Your plan works until $_expiryText.',
      success: true,
    );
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
    final cardBgColor = isDarkMode
        ? AppColor.darkSurface
        : const Color(0xFFFFF7F8);
    final cardBorderColor = isDarkMode
        ? AppColor.darkBorder
        : const Color(0xFFE5D5D7);
    final valueColor = isDarkMode
        ? AppColor.darkTextSecondary
        : const Color(0xFF4B5563);

    final subscription = _subscription;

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
                // Header Back Button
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

                // Red Title: Your current Plan
                Text(
                  'Your current Plan',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),

                SizedBox(height: 3.h),

                if (subscription != null) ...[
                  // Current Plan Details Card
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: cardBgColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cardBorderColor, width: 1.2),
                    ),
                    child: Column(
                      children:
                          _detailRows(subscription)
                              .expand(
                                (row) => [
                                  _PlanDetailRow(
                                    label: row.$1,
                                    value: row.$2,
                                    textColor: textColor,
                                    valueColor: valueColor,
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: cardBorderColor,
                                  ),
                                ],
                              )
                              .toList()
                            ..removeLast(), // No divider after the last row
                    ),
                  ),

                  SizedBox(height: 3.5.h),

                  if (_renewalFailed) ...[
                    _RenewalFailedNotice(onUpdateCard: _openUpdateCard),
                    SizedBox(height: 2.5.h),
                  ],

                  AppElevatedButton(
                    text: 'Manage Card',
                    onPressed: _openUpdateCard,
                  ),
                  SizedBox(height: 2.5.h),

                  // Only a plan that will charge the card again can be
                  // cancelled (false for granted, expired, cancelled plans).
                  if (subscription.renewsAutomatically)
                    SizedBox(
                      width: double.infinity,
                      child: AppOutlinedButton(
                        text: 'Cancel Subscription',
                        textColor: AppColor.primary,
                        borderColor: AppColor.primary,
                        onPressed: _cancelSubscription,
                      ),
                    ),
                ] else if (_loadFailed)
                  Padding(
                    padding: EdgeInsets.only(top: 4.h),
                    child: Column(
                      children: [
                        Text(
                          'Your plan could not be loaded.',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 15,
                            color: textColor,
                          ),
                        ),
                        SizedBox(height: 3.h),
                        Center(
                          child: SizedBox(
                            width: 60.w,
                            child: AppElevatedButton(
                              text: 'Retry',
                              onPressed: _loadSubscription,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                SizedBox(height: 3.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// (label, value) rows for the details card.
  List<(String, String)> _detailRows(UserSubscription subscription) {
    final type = subscription.isTrial
        ? 'Free Trial'
        : subscription.isExpired
        ? 'Expired'
        : subscription.plan?.name ?? subscription.label ?? 'Paid';
    // Nothing can be sent on a channel the plan doesn't include (e.g. an
    // expired plan: `channels: []`); otherwise null means no limit.
    // With a cap: "42 of 100".
    String remaining(int? value, int? limit, String channel) {
      if (!subscription.channels.contains(channel)) return '0';
      if (value == null) return 'Unlimited';
      return limit == null ? '$value' : '$value of $limit';
    }

    final resetsAt = subscription.limitsResetAt;

    final renewal = subscription.renewsAutomatically
        ? subscription.renewal
        : null;
    final nextCharge = renewal?.nextChargeAt ?? subscription.expiresAt;
    final card = renewal?.cardLast4 == null
        ? null
        : '${PaymentMethodModel.brandLabel(renewal?.cardBrand ?? '')} '
              '•••• ${renewal!.cardLast4}';

    return [
      ('Subscription type', type),
      (
        'Emails Remaining',
        remaining(
          subscription.emailsRemaining,
          subscription.emailLimit,
          'email',
        ),
      ),
      // SMS is only part of paid plans (always 0 on a trial).
      if (subscription.isPaid)
        (
          'SMS Remaining',
          remaining(subscription.smsRemaining, subscription.smsLimit, 'sms'),
        ),
      // WhatsApp too, once it is switched on and the plan includes it.
      if (subscription.isPaid && subscription.hasWhatsApp)
        (
          'WhatsApp Remaining',
          remaining(
            subscription.whatsappRemaining,
            subscription.whatsappLimit,
            'whatsapp',
          ),
        ),
      // Monthly limits on a paid plan (null when nothing is capped).
      if (subscription.isPaid && resetsAt != null)
        ('Limits reset on', DateFormatter.date(resetsAt)),
      if (subscription.isPaid && subscription.renewsAutomatically) ...[
        (
          'Renews on',
          nextCharge == null ? '—' : DateFormatter.date(nextCharge),
        ),
        if (renewal?.formattedAmount != null)
          ('Next charge', renewal!.formattedAmount!),
        if (card != null) ('Card', card),
      ] else
        ('Expiry date', _expiryText),
    ];
  }
}

/// Red box when the last automatic renewal failed: the server retries once a
/// day and turns renewal off after 3 failures, so the user should update the
/// card.
class _RenewalFailedNotice extends StatelessWidget {
  const _RenewalFailedNotice({required this.onUpdateCard});

  final VoidCallback onUpdateCard;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.5.h),
      decoration: BoxDecoration(
        color: AppColor.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColor.primary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Renewal payment failed',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColor.primary,
            ),
          ),
          SizedBox(height: 0.5.h),
          Text(
            "We couldn't charge your card for your plan. We will try again "
            'tomorrow. Update your card to keep your plan running.',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: AppColor.primary,
              height: 1.4,
            ),
          ),
          SizedBox(height: 1.5.h),
          SizedBox(
            width: double.infinity,
            child: AppElevatedButton(
              text: 'Update Card',
              onPressed: onUpdateCard,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanDetailRow extends StatelessWidget {
  const _PlanDetailRow({
    required this.label,
    required this.value,
    required this.textColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color textColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.2.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          SizedBox(width: 3.w),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
