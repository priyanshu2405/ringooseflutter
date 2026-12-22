class AppMessages {
  AppMessages._();

  static const String noInternetTxt = 'Internet not available';
  static const String timeoutTxt =
      'The server is taking too long to respond. Please try again.';
  static const String somethingWentWrongTxt = 'Something went wrong!';

  /// The phone is online but the server could not be reached or dropped the
  /// connection (not the same as no internet).
  static const String serverUnreachableTxt =
      'Could not reach Ringaroos. Please check your connection and try again.';
}
