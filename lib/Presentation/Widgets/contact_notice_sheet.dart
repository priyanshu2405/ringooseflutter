import 'package:flutter/material.dart';

import '../../Data/models/user_model.dart';
import '../../Services/auth_service.dart';
import '../../Utils/hive_service.dart';
import 'app_bottom_sheet.dart';

/// The emergency contacts notice (client request, Dec 2026), instead of
/// contacts confirming by link: the user tells their contacts they will get
/// messages from Ringaroos, and accepts that Ringaroos isn't responsible
/// for how their contacts respond.
///
/// Shown before sign-up (sent with the registration) and once to users who
/// signed up before it existed (recorded with `POST /me/contact-notice`).
/// It can't be dismissed: only "I Understand".
class ContactNoticeSheet {
  const ContactNoticeSheet._();

  static const String title = 'Your Emergency Contacts';

  static const String message =
      'Please let each person you add as an emergency contact know that they '
      'will receive emergency messages from Ringaroos on your behalf.\n\n'
      'Ringaroos does not take responsibility for an emergency contact '
      'responding late or not responding.';

  static const String buttonText = 'I Understand';

  /// Shows the notice; completes when "I Understand" is tapped.
  static Future<void> show(BuildContext context, {bool isDarkMode = false}) {
    return AppBottomSheet.show<void>(
      context: context,
      title: title,
      subtitle: message,
      primaryButtonText: buttonText,
      isDarkMode: isDarkMode,
      dismissible: false,
      onPrimaryPressed: () => Navigator.of(context).pop(),
    );
  }

  /// Users who signed up before the notice: shown once, then recorded on the
  /// server (and on the phone, so it isn't asked again while offline).
  static Future<void> showOnceIfNeeded(
    BuildContext context,
    UserModel? user, {
    bool isDarkMode = false,
  }) async {
    if (user == null || HiveService.contactNoticeAccepted) return;
    if (user.contactNoticeAcceptedAt != null) {
      await HiveService.setContactNoticeAccepted(true);
      return;
    }
    if (_showing) return;
    _showing = true;
    try {
      await show(context, isDarkMode: isDarkMode);
      await HiveService.setContactNoticeAccepted(true);
      await AuthService.acceptContactNotice();
    } finally {
      _showing = false;
    }
  }

  static bool _showing = false;
}
