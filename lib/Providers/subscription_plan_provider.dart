import 'package:flutter/foundation.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/plans_response.dart';
import '../Data/models/user_model.dart';
import '../Services/subscription_service.dart';
import '../Services/user_service.dart';

/// What the screen should tell the user after a trial / subscribe attempt.
/// An empty [message] means show nothing (e.g. no internet, which ApiFun
/// already reports).
class PlanActionResult {
  const PlanActionResult({required this.success, this.message = ''});

  final bool success;
  final String message;
}

/// State for the "Choose your plan" screen: loads the plans, the Square
/// settings and the user's free-trial status, and starts the free trial.
/// Buying a plan happens on the Payment Details screen.
class SubscriptionPlanProvider extends ChangeNotifier {
  bool _isLoading = false;
  bool _isProcessing = false;
  String? _errorMessage;
  List<PlanModel> _plans = const [];
  TrialModel? _trial;
  PaidLimits? _paidLimits;
  TrialStatus? _trialStatus;
  UserSubscription? _subscription;
  PaymentsConfig? _payments;

  /// Loading the plans (replaces the carousel with the loader).
  bool get isLoading => _isLoading;

  /// A trial / checkout call is running (full-screen loader).
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  List<PlanModel> get plans => _plans;

  /// The trial's limits (days, email only, email limit) from `GET /plans`.
  TrialModel? get trial => _trial;

  /// Monthly email / SMS limits of the paid plans from `GET /plans`.
  PaidLimits? get paidLimits => _paidLimits;

  /// Square settings from `GET /plans`, to open the card form.
  PaymentsConfig? get payments => _payments;

  /// The Free Trial card shows while the trial is active or can still be
  /// started, and hides once it was used and has ended. When the user's
  /// status is unknown (e.g. `GET /subscription` failed) it is shown and the
  /// server answers 409 `trial_already_used` if needed.
  bool get showTrialCard {
    if (_trial == null) return false;
    final status = _trialStatus;
    return status == null || status.active || status.canStart;
  }

  /// The user's plan; null when `GET /subscription` failed.
  UserSubscription? get subscription => _subscription;

  /// False while the current paid plan blocks buying another (the Subscribe
  /// buttons hide). Unknown → shown, and the server answers 409
  /// `already_subscribed` if needed.
  bool get canBuyPlan => _subscription?.canBuyPlan ?? true;

  /// `GET /plans` and `GET /subscription` (for `subscription.trial`)
  /// together.
  Future<void> loadPlans() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final plansCall = SubscriptionService.fetchPlans();
    final subscriptionCall = SubscriptionService.fetchSubscription();
    final (result, response) = await plansCall;
    final (subscription, _) = await subscriptionCall;

    if (result != null) {
      _plans = result.plans;
      _trial = result.trial;
      _paidLimits = result.paidLimits;
      _payments = result.payments;
    } else {
      _errorMessage = response.message;
    }
    _trialStatus = subscription?.trial;
    _subscription = subscription;

    _isLoading = false;
    notifyListeners();
  }

  /// `POST /subscription/trial`.
  Future<PlanActionResult> startTrial() async {
    _setProcessing(true);
    final response = await SubscriptionService.startTrial();
    _setProcessing(false);

    if (response.isSuccess) {
      UserService.fetchMe(); // Refresh the saved plan in the background.
      if (response.statusCode == 200) {
        return const PlanActionResult(
          success: true,
          message: 'You are already on the free trial.',
        );
      }
      return PlanActionResult(success: true, message: _trialStartedMessage());
    }

    switch (response.code) {
      case ApiErrorCodes.trialAlreadyUsed:
        return const PlanActionResult(
          success: false,
          message:
              'You have already used your free trial. Please choose a paid '
              'plan.',
        );
      case ApiErrorCodes.alreadySubscribed:
        return const PlanActionResult(
          success: false,
          message: 'You already have an active plan.',
        );
    }
    return PlanActionResult(success: false, message: _errorText(response));
  }

  String _trialStartedMessage() {
    final trial = _trial;
    if (trial == null) return 'Your free trial has started.';
    return 'Your ${trial.days}-day free trial has started. Alerts are sent by '
        'email only, up to ${trial.emailLimit} emails.';
  }

  /// Empty for no internet (snackbar) and 401 (sign-in), handled by ApiFun;
  /// server errors never show their details.
  String _errorText(ApiResponse response) {
    if (response.code == ApiErrorCodes.noInternet ||
        response.statusCode == 401) {
      return '';
    }
    if (response.statusCode >= 500) return 'Something went wrong!';
    return response.message;
  }

  void _setProcessing(bool value) {
    _isProcessing = value;
    notifyListeners();
  }
}
