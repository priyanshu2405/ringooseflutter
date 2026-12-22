/// Endpoints of the Ringaroos API (see the API Integration Guide).
///
/// Every path is relative to [baseUrl]. Endpoints marked "Public" need no
/// token; all others are sent with `Authorization: Bearer <token>`.
class ApiConstants {
  ApiConstants._();

  // TODO: confirm the production address before release (this is the test server).
  static const String baseUrl = 'https://ringaroos.vads.ca/api/';

  // ========== Accounts & sign-in ==========
  static const String register = 'register'; // POST — Public
  static const String login = 'login'; // POST — Public
  static const String deviceChangeRequests =
      'device-change-requests'; // POST — Public
  static const String passwordForgot = 'password/forgot'; // POST — Public
  static const String passwordReset = 'password/reset'; // POST — Public
  static const String passwordChange = 'password/change'; // POST
  static const String logout = 'logout'; // POST
  static const String account = 'account'; // DELETE (body: password)
  static const String me = 'me'; // GET, PATCH
  static const String contactNotice = 'me/contact-notice'; // POST

  // ========== Email & phone confirmation ==========
  static const String emailVerifyResend = 'email/verify/resend'; // POST
  static const String otpRequest = 'otp/request'; // POST
  static const String otpConfirm = 'otp/confirm'; // POST
  /// POST `{ "channel": "email" | "phone" }`: resends the user's own email link
  /// or phone code.
  static const String verificationResend = 'verification/resend';

  // ========== Emergency contacts ==========
  static const String emergencyContacts = 'emergency-contacts'; // GET, POST

  /// PUT, DELETE
  static String emergencyContact(int id) => 'emergency-contacts/$id';

  /// POST — resend a contact's confirmation.
  static String emergencyContactVerification(int id) =>
      'emergency-contacts/$id/verification';

  // ========== Fake calls ==========
  static const String fakeCalls = 'fake-calls'; // POST

  /// GET — status of one call (check before ringing from a push).
  static String fakeCall(int id) => 'fake-calls/$id';

  /// POST multipart — photos[] or video, lat, lng, captured_at.
  static String fakeCallAnswered(int id) => 'fake-calls/$id/answered';

  /// POST — no body.
  static String fakeCallDeclined(int id) => 'fake-calls/$id/declined';

  /// POST — cancels a scheduled call before it rings (409 if already over).
  static String fakeCallCancel(int id) => 'fake-calls/$id/cancel';

  // ========== Alerts ==========
  static const String alerts = 'alerts'; // GET
  static String alertResolve(int id) => 'alerts/$id/resolve'; // POST

  /// GET — one alert, with its `dispatch_status` (after `async=1`).
  static String alert(int id) => 'alerts/$id';

  /// POST (start) / DELETE (stop) live location sharing for an alert.
  static String alertTracking(int id) => 'alerts/$id/tracking';

  /// POST — send one or up to 50 recorded positions while sharing is active.
  static String alertLocations(int id) => 'alerts/$id/locations';

  // ========== Plans, subscription & payments ==========
  static const String plans = 'plans'; // GET — Public
  static const String subscription = 'subscription'; // GET
  static const String subscriptionTrial = 'subscription/trial'; // POST
  /// POST — Square: plan, source_id, idempotency_key, auto_renew.
  static const String subscriptionCheckoutSquare =
      'subscription/checkout/square';
  static const String subscriptionAutoRenew = 'subscription/auto-renew'; // POST
  static const String links = 'links'; // GET — Public (terms, privacy)
  static const String subscriptionCancel = 'subscription/cancel'; // POST
  static const String paymentMethods = 'payment-methods'; // GET
  static String paymentMethod(String id) => 'payment-methods/$id'; // DELETE
  static const String purchases = 'purchases'; // POST — Google Play only

  // ========== Push notifications ==========
  static const String devicesPushToken = 'devices/push-token'; // POST, DELETE
}

/// Machine-readable `code` values the API returns. Branch on these, never on
/// the human `message`.
class ApiErrorCodes {
  ApiErrorCodes._();

  // General
  static const String validationFailed = 'validation_failed'; // 422
  static const String unauthenticated = 'unauthenticated'; // 401
  static const String forbidden = 'forbidden'; // 403
  static const String notFound = 'not_found'; // 404
  static const String methodNotAllowed = 'method_not_allowed'; // 405
  static const String tooManyRequests = 'too_many_requests'; // 429
  static const String serverError = 'server_error'; // 5xx

  // Account
  static const String deviceChangeRequired = 'device_change_required'; // 409
  static const String verificationRequired = 'verification_required'; // 403
  static const String upgradeRequired = 'upgrade_required'; // 403

  /// The paid plan's monthly email / SMS limit is used up (403, also an
  /// alert's `dispatch_code`). Not an upgrade: show the message instead.
  static const String monthlyLimitReached = 'monthly_limit_reached'; // 403

  // Contacts & fake calls
  static const String contactLimitReached = 'contact_limit_reached'; // 422
  static const String duplicateContact = 'duplicate_contact'; // 422
  static const String channelUnavailable = 'channel_unavailable'; // 422
  static const String noContacts = 'no_contacts'; // 422
  static const String contactsNotConfirmed = 'contacts_not_confirmed'; // 422
  static const String noActiveContacts = 'no_active_contacts'; // 422
  static const String deliveryFailed = 'delivery_failed'; // 502
  static const String callDeclined = 'call_declined'; // 409
  static const String callExpired = 'call_expired'; // 409

  // Subscription & payments
  static const String alreadySubscribed = 'already_subscribed'; // 409
  static const String trialAlreadyUsed = 'trial_already_used'; // 409
  static const String noSubscription = 'no_subscription'; // 409
  static const String planNotFound = 'plan_not_found'; // 422
  static const String paymentsUnavailable = 'payments_unavailable'; // 503
  static const String paymentProviderError = 'payment_provider_error'; // 502
  static const String paymentDeclined = 'payment_declined'; // 402
  static const String noCardOnFile = 'no_card_on_file'; // 409

  // App-side (never sent by the server)
  static const String noInternet = 'no_internet';
  static const String timeout = 'timeout';
  static const String invalidResponse = 'invalid_response';
}
