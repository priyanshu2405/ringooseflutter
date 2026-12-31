import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';
import 'package:app_flutter_ringaroos/Themes/app_color.dart';
import 'package:app_flutter_ringaroos/Themes/app_theme.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_elevated_button.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/app_bottom_sheet.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/plan_card.dart';
import 'package:app_flutter_ringaroos/Presentation/Settings/payment_details_screen.dart';
import 'package:app_flutter_ringaroos/Presentation/Widgets/simple_loader.dart';
import 'package:app_flutter_ringaroos/Data/models/plans_response.dart';
import 'package:app_flutter_ringaroos/Data/models/user_model.dart';
import 'package:app_flutter_ringaroos/Utils/date_formatter.dart';
import 'package:app_flutter_ringaroos/Providers/subscription_plan_provider.dart';
import 'package:provider/provider.dart';

/// Screen allowing the user to select and purchase a subscription plan.
/// The plans come from `GET /plans`.
class SubscriptionPlanScreen extends StatelessWidget {
  const SubscriptionPlanScreen({super.key, this.isDarkMode = false});

  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SubscriptionPlanProvider()..loadPlans(),
      child: _SubscriptionPlanView(isDarkMode: isDarkMode),
    );
  }
}

class _SubscriptionPlanView extends StatefulWidget {
  const _SubscriptionPlanView({required this.isDarkMode});

  final bool isDarkMode;

  @override
  State<_SubscriptionPlanView> createState() => _SubscriptionPlanViewState();
}

class _SubscriptionPlanViewState extends State<_SubscriptionPlanView> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.88);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Subscribe: checkout → Stripe payment sheet → plan activated.
  /// Subscribe: Payment Details (renewal notice, then Square's card form).
  Future<void> _onSubscribe(PlanModel plan) async {
    final provider = context.read<SubscriptionPlanProvider>();
    final payments = provider.payments;
    if (payments == null || !payments.canPay) {
      _showResult(
        const PlanActionResult(
          success: false,
          message:
              'Card payments are not available right now. Please try again '
              'later.',
        ),
      );
      return;
    }

    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PaymentDetailsScreen(
          plan: plan,
          payments: payments,
          isDarkMode: widget.isDarkMode,
        ),
      ),
    );
    // Reload so the cards reflect the new plan, or the one the server
    // reported (409 `already_subscribed` when this screen was out of date).
    if (mounted) provider.loadPlans();
  }

  /// Free trial: `POST /subscription/trial`.
  Future<void> _onFreeTrial() async {
    final result = await context.read<SubscriptionPlanProvider>().startTrial();
    _showResult(result);
  }

  /// Free-trial points, using the limits from `trial` in `GET /plans`.
  List<String> _trialFeatures(TrialModel trial) => [
    if (trial.emailOnly) 'Email alerts only',
    'Up to ${trial.emailLimit} emails during the trial',
    'Emergency contacts',
    'Custom emergency messages',
    'No payment required',
    'One free trial per person',
    'Upgrade anytime for more ways to send alerts',
  ];

  /// Why Subscribe is hidden: switching plans mid-period isn't supported, so
  /// a renewing plan has to be cancelled and the last 3 days reached first.
  String _unavailableText(PlanModel plan, UserSubscription subscription) {
    final isCurrent = subscription.plan?.slug == plan.slug;
    final ends = subscription.expiresAt;
    final until = ends == null ? '' : ' until ${DateFormatter.date(ends)}';
    if (isCurrent) return 'Your current plan$until.';
    return subscription.renewsAutomatically
        ? 'You can change plans after you cancel your current plan and it '
              'reaches its last 3 days.'
        : 'Available in the last 3 days of your current plan.';
  }

  void _showResult(PlanActionResult result) {
    if (!mounted || result.message.isEmpty) return;
    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: result.message,
      primaryButtonText: 'Ok',
      isDarkMode: widget.isDarkMode,
      onPrimaryPressed: () => Navigator.pop(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDarkMode
        ? AppColor.darkBackground
        : AppColor.lightBackground;
    final textColor = widget.isDarkMode ? AppColor.white : AppColor.black;
    final provider = context.watch<SubscriptionPlanProvider>();
    final trial = provider.trial;

    final cards = <Widget>[
      // Hidden once the trial was used and has ended (subscription.trial).
      if (trial != null && provider.showTrialCard)
        PlanCard(
          title: 'FREE TRIAL',
          price: 'FREE',
          period: '${trial.days} Days',
          features: _trialFeatures(trial),
          buttonText: 'START FREE TRIAL',
          onPressed: _onFreeTrial,
          isDarkMode: widget.isDarkMode,
          isTrial: true,
        ),
      for (final plan in provider.plans)
        PlanCard(
          title: plan.name.toUpperCase(),
          price: plan.formattedPrice,
          period: plan.durationLabel,
          features: plan.cardFeatures(provider.paidLimits),
          savingsPercent: plan.savingsAgainst(
            PlanModel.monthlyIn(provider.plans),
          ),
          buttonText: 'SUBSCRIBE',
          onPressed: () => _onSubscribe(plan),
          // A plan that renews, or has more than 3 days left, can't be
          // bought again yet (409 `already_subscribed`).
          footer: provider.canBuyPlan
              ? null
              : _PlanUnavailable(
                  message: _unavailableText(plan, provider.subscription!),
                  textColor: textColor,
                ),
          isDarkMode: widget.isDarkMode,
        ),
    ];

    return LoadingOverlay(
      isLoading: provider.isProcessing,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Back Button
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                child: Align(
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
              ),

              SizedBox(height: 0.5.h),

              // Red Title: Choose your plan
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 5.w),
                child: Text(
                  'Choose your plan',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColor.primary,
                  ),
                ),
              ),

              SizedBox(height: 3.h),

              // Carousel Cards PageView (Free Trial first, then paid plans)
              Expanded(
                child: provider.isLoading
                    ? showSimpleLoaderOverlay()
                    : cards.isEmpty
                    ? _PlansError(
                        message: provider.errorMessage,
                        textColor: textColor,
                        onRetry: provider.loadPlans,
                      )
                    : PageView.builder(
                        controller: _pageController,
                        itemCount: cards.length,
                        onPageChanged: (index) {
                          setState(() {
                            _currentPage = index;
                          });
                        },
                        itemBuilder: (context, index) => Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 2.w,
                            vertical: 1.h,
                          ),
                          child: cards[index],
                        ),
                      ),
              ),

              SizedBox(height: 2.h),

              // Page Indicator Dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(cards.length, (index) {
                  final isSelected = _currentPage == index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: EdgeInsets.symmetric(horizontal: 1.w),
                    width: isSelected ? 2.5.w : 2.w,
                    height: isSelected ? 2.5.w : 2.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppColor.primary
                          : AppColor.primary.withValues(alpha: 0.3),
                    ),
                  );
                }),
              ),

              SizedBox(height: 3.h),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown on a plan card instead of Subscribe while the current plan blocks
/// buying.
class _PlanUnavailable extends StatelessWidget {
  const _PlanUnavailable({required this.message, required this.textColor});

  final String message;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: textColor,
          height: 1.4,
        ),
      ),
    );
  }
}

/// Shown when the plans could not be loaded (or none came back).
class _PlansError extends StatelessWidget {
  const _PlansError({
    required this.message,
    required this.textColor,
    required this.onRetry,
  });

  final String? message;
  final Color textColor;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              (message == null || message!.isEmpty)
                  ? 'No plans are available right now.'
                  : message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                color: textColor,
              ),
            ),
            SizedBox(height: 2.5.h),
            AppElevatedButton(text: 'Retry', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
