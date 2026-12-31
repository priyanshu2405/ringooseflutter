import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../Data/models/plans_response.dart';
import '../../Data/models/user_model.dart';
import '../../Services/subscription_service.dart';
import '../../Themes/app_color.dart';
import '../../Themes/app_theme.dart';
import '../../Utils/date_formatter.dart';
import '../Widgets/api_error_sheet.dart';
import '../Widgets/app_elevated_button.dart';
import '../Widgets/plan_card.dart';
import '../Widgets/simple_loader.dart';
import 'subscription_plan_screen.dart';

/// "Your Paid plan": the user's paid plan from `GET /subscription`, or an
/// invitation to choose one when they are on the free trial / expired.
class PaidPlanScreen extends StatefulWidget {
  const PaidPlanScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  State<PaidPlanScreen> createState() => _PaidPlanScreenState();
}

class _PaidPlanScreenState extends State<PaidPlanScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;
  UserSubscription? _subscription;

  /// The paid plans' monthly limits (`paid_limits` in `GET /plans`), shown
  /// first on the card as on the plan cards ("Up to 200 SMS per month").
  PaidLimits? _paidLimits;

  /// All plans, for the saving against Monthly.
  List<PlanModel> _plans = const [];

  @override
  void initState() {
    super.initState();
    _loadSubscription();
  }

  /// `GET /subscription`, plus `GET /plans` for the monthly limits.
  Future<void> _loadSubscription() async {
    setState(() => _isLoading = true);
    final plansCall = SubscriptionService.fetchPlans();
    final (subscription, response) =
        await SubscriptionService.fetchSubscription();
    final (plans, _) = await plansCall;
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (plans?.paidLimits != null) _paidLimits = plans!.paidLimits;
      if (plans != null) _plans = plans.plans;
      _loadFailed = subscription == null;
      if (subscription != null) _subscription = subscription;
    });
    if (subscription == null) ApiErrorSheet.show(context, response);
  }

  Future<void> _openPlans() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubscriptionPlanScreen(isDarkMode: widget.isDarkMode),
      ),
    );
    if (mounted) _loadSubscription(); // The user may have subscribed.
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = widget.isDarkMode ? AppColor.white : AppColor.black;
    final subscription = _subscription;
    final plan = subscription?.plan;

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

                // Title: Your Paid plan
                Text(
                  'Your Paid plan',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),

                SizedBox(height: 3.h),

                if (_isLoading && subscription == null)
                  const SizedBox.shrink()
                else if (_loadFailed && subscription == null)
                  _InfoMessage(
                    message: 'Your plan could not be loaded.',
                    buttonText: 'Retry',
                    onPressed: _loadSubscription,
                    textColor: textColor,
                  )
                else if (subscription != null &&
                    subscription.isPaid &&
                    plan != null)
                  PlanCard(
                    title: plan.name.toUpperCase(),
                    price: plan.formattedPrice,
                    period: plan.durationLabel,
                    features: plan.cardFeatures(_paidLimits),
                    savingsPercent: plan.savingsAgainst(
                      PlanModel.monthlyIn(_plans),
                    ),
                    isDarkMode: widget.isDarkMode,
                    footer: _PlanStatus(
                      subscription: subscription,
                      textColor: textColor,
                    ),
                  )
                else
                  _InfoMessage(
                    message: subscription?.isExpired ?? false
                        ? 'Your plan has expired. Choose a plan to keep '
                              'alerting your contacts.'
                        : "You don't have a paid plan yet. Upgrade to alert "
                              'your contacts by '
                              '${(_paidLimits?.whatsappOffered ?? false) ? 'SMS or WhatsApp' : 'SMS'} too.',
                    buttonText: 'View Plans',
                    onPressed: _openPlans,
                    textColor: textColor,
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

/// Bottom of the paid plan card: "Active until …" and whether it renews.
class _PlanStatus extends StatelessWidget {
  const _PlanStatus({required this.subscription, required this.textColor});

  final UserSubscription subscription;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final renews = subscription.renewsAutomatically;
    // Renewing: the next charge date; otherwise the end of the plan.
    final date = renews
        ? subscription.renewal?.nextChargeAt ?? subscription.expiresAt
        : subscription.expiresAt;
    final status = date == null
        ? 'Active'
        : renews
        ? 'Renews on ${DateFormatter.date(date)}'
        : 'Active until ${DateFormatter.date(date)}';
    final renewal = renews
        ? 'Renews automatically. We will notify you before each charge.'
        : 'Will not renew';

    return Center(
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.2.h),
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF22C55E),
                  size: 18,
                ),
                SizedBox(width: 2.w),
                Text(
                  status,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 1.h),
          Text(
            renewal,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              color: textColor.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// A short message with one action (no paid plan, or loading failed).
class _InfoMessage extends StatelessWidget {
  const _InfoMessage({
    required this.message,
    required this.buttonText,
    required this.onPressed,
    required this.textColor,
  });

  final String message;
  final String buttonText;
  final VoidCallback onPressed;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 4.h),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 15,
              height: 1.4,
              color: textColor,
            ),
          ),
          SizedBox(height: 3.h),
          Center(
            child: SizedBox(
              width: 60.w,
              child: AppElevatedButton(text: buttonText, onPressed: onPressed),
            ),
          ),
        ],
      ),
    );
  }
}
