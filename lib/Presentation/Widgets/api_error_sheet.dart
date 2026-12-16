import 'package:flutter/material.dart';

import '../../Data/core/api_constants.dart';
import '../../Data/core/api_functions.dart';
import 'app_bottom_sheet.dart';

/// Shows why an API call failed, following the guide's error rules:
/// - nothing for no internet (snackbar) or 401 (sign-in), handled by ApiFun;
/// - "Something went wrong!" for server errors (never their details);
/// - otherwise the first validation error among [fields], else the message.
class ApiErrorSheet {
  const ApiErrorSheet._();

  static void show(
    BuildContext context,
    ApiResponse response, {
    List<String> fields = const [],
    bool isDarkMode = false,
  }) {
    if (response.code == ApiErrorCodes.noInternet ||
        response.statusCode == 401) {
      return;
    }

    String? message;
    if (response.statusCode >= 500) {
      message = 'Something went wrong!';
    } else if (response.code == ApiErrorCodes.tooManyRequests) {
      message = 'Too many attempts. Please wait a minute and try again.';
    } else {
      for (final field in fields) {
        message ??= response.fieldError(field);
      }
      message ??= response.message;
    }

    AppBottomSheet.show(
      context: context,
      title: 'Message',
      subtitle: message.isEmpty ? 'Something went wrong!' : message,
      primaryButtonText: 'Ok',
      isDarkMode: isDarkMode,
    );
  }
}
