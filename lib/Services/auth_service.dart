import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/user_model.dart';
import '../Utils/hive_service.dart';
import 'fake_call_coordinator.dart';
import 'live_location_service.dart';
import 'push_service.dart';
import 'user_service.dart';

/// API calls for signing in and passwords.
class AuthService {
  const AuthService._();

  /// Native channel in MainActivity.kt; answers `deviceId` with ANDROID_ID.
  static const MethodChannel _androidChannel = MethodChannel(
    'com.ringaroos.app/device_settings',
  );

  static String? _deviceUdid;

  /// This phone's unique id, sent as `device_udid` (one account per phone).
  ///
  /// - Android: `ANDROID_ID` from MainActivity.kt (survives reinstalls;
  ///   changes on factory reset). device_info_plus is not used here because
  ///   its `androidInfo.id` is the firmware build label, shared by many
  ///   phones.
  /// - iOS: `identifierForVendor` from device_info_plus (changes only if
  ///   every app from this developer is removed from the phone).
  ///
  /// Returns an empty string if the platform gives none (not cached, so the
  /// next call tries again).
  static Future<String> deviceUdid() async {
    final cached = _deviceUdid;
    if (cached != null) return cached;

    var id = '';
    try {
      if (Platform.isAndroid) {
        id = await _androidChannel.invokeMethod<String>('deviceId') ?? '';
      } else if (Platform.isIOS) {
        final iosInfo = await DeviceInfoPlugin().iosInfo;
        id = iosInfo.identifierForVendor ?? '';
      }
    } catch (e) {
      debugPrint('AuthService: device id unavailable: $e');
    }
    if (id.isNotEmpty) _deviceUdid = id;
    return id;
  }

  /// `POST /register` (public): creates the account, starts the free trial
  /// and returns the token (201: `{ user, token, verification,
  /// trial_started }`).
  ///
  /// - [ageGroup] is `18_plus` or `under_18`; `under_18` also needs
  ///   [guardianConsent] `true` (a parent or guardian agrees, since a card is
  ///   needed after the free trial).
  /// - [gender] is sent as given (the API example uses lowercase, `female`).
  /// - [phone] is the number as typed; [phoneCountryCode] e.g. `+1`.
  /// - [country] is the two-letter code, e.g. `CA`.
  /// - Email, phone and the device id must each be unused (422 on that field).
  ///
  /// On success the token and the profile are saved (the user is signed in);
  /// the user is null on failure.
  static Future<(UserModel?, ApiResponse)> register({
    required String firstName,
    required String lastName,
    required String ageGroup,
    required String gender,
    required String phone,
    required String phoneCountryCode,
    required String country,
    required String email,
    required String password,
    required bool termsAccepted,
    bool contactNoticeAccepted = false,
    bool? guardianConsent,
  }) async {
    final response = await ApiFun.post(ApiConstants.register, {
      'first_name': firstName,
      'last_name': lastName,
      'age_group': ageGroup,
      'gender': gender,
      'phone': phone,
      'phone_country_code': phoneCountryCode,
      'country': country,
      'email': email,
      'password': password,
      'password_confirmation': password,
      'device_udid': await deviceUdid(),
      'terms_accepted': termsAccepted,
      if (contactNoticeAccepted) 'contact_notice_accepted': true,
      'guardian_consent': ?guardianConsent,
    });
    return (await _signIn(response), response);
  }

  /// `POST /login` (public), by phone number only. 200: `{ user, token,
  /// verification }`.
  ///
  /// - Wrong details: 422 with the error under `login`.
  /// - 409 `device_change_required` when the account belongs to another
  ///   phone; carries `device_change_request_id` (show Device change Request).
  /// - [rememberMe] `false` makes the token last one day.
  ///
  /// On success the token and the profile are saved; the user is null on
  /// failure.
  static Future<(UserModel?, ApiResponse)> login({
    required String phone,
    required String phoneCountryCode,
    required String password,
    required bool rememberMe,
  }) async {
    final response = await ApiFun.post(ApiConstants.login, {
      'login': phone,
      'phone_country_code': phoneCountryCode,
      'password': password,
      'device_udid': await deviceUdid(),
      'remember_me': rememberMe,
    });
    return (await _signIn(response), response);
  }

  /// Saves the session from a `/register` or `/login` answer:
  /// `{ user, token, verification }`. The top-level `verification` is kept
  /// inside the saved profile, where [UserModel.verification] reads it.
  static Future<UserModel?> _signIn(ApiResponse response) async {
    final data = response.data;
    if (!response.isSuccess || data is! Map<String, dynamic>) return null;
    final token = data['token']?.toString() ?? '';
    final user = data['user'];
    if (token.isEmpty || user is! Map<String, dynamic>) return null;

    await HiveService.setAccessToken(token);
    return UserService.saveUser({
      ...user,
      if (data['verification'] is Map) 'verification': data['verification'],
    }, replace: true);
  }

  /// `POST /password/forgot` (public) by phone: texts a 6-digit reset code
  /// (valid 10 minutes, 5 tries). The answer is the same whether or not the
  /// account exists. Limited to 6 a minute.
  static Future<ApiResponse> forgotPassword({
    required String phone,
    required String phoneCountryCode,
  }) {
    return ApiFun.post(ApiConstants.passwordForgot, {
      'login': phone,
      'phone_country_code': phoneCountryCode,
    });
  }

  /// `POST /password/reset` (public) with the SMS [code]. Every signed-in
  /// phone is signed out; 200 "Password has been reset.". A wrong or expired
  /// code answers 422.
  static Future<ApiResponse> resetPassword({
    required String phone,
    required String phoneCountryCode,
    required String code,
    required String newPassword,
  }) {
    return ApiFun.post(ApiConstants.passwordReset, {
      'phone': phone,
      'phone_country_code': phoneCountryCode,
      'code': code,
      'password': newPassword,
      'password_confirmation': newPassword,
    });
  }

  /// `POST /me/contact-notice`: the user accepted the emergency contacts
  /// notice ([ContactNoticeSheet]). Quiet: no "No internet" message.
  static Future<ApiResponse> acceptContactNotice() {
    return ApiFun.postQuiet(ApiConstants.contactNotice, const {});
  }

  /// `POST /otp/confirm`: confirms the phone with the [code] (five tries per
  /// code); a wrong or expired code answers 422.
  static Future<ApiResponse> confirmPhoneCode(String code) {
    return ApiFun.post(ApiConstants.otpConfirm, {
      'channel': 'sms',
      'code': code,
    });
  }

  /// `POST /verification/resend`: [channel] `email` sends the confirmation
  /// link again, `phone` a new 6-digit SMS code.
  static Future<ApiResponse> resendVerification(String channel) {
    return ApiFun.post(ApiConstants.verificationResend, {'channel': channel});
  }

  /// `POST /device-change-requests` (public): asks an admin to approve this
  /// new phone. Phone, email and password must all belong to the same account
  /// (422 otherwise) and this phone's id must differ from the registered one.
  /// 201 `{ message, device_change_request_id, status: "pending" }`; sending
  /// it again returns 200 without creating a duplicate.
  static Future<ApiResponse> requestDeviceChange({
    required String phone,
    required String phoneCountryCode,
    required String email,
    required String password,
  }) async {
    return ApiFun.post(ApiConstants.deviceChangeRequests, {
      'phone': phone,
      'phone_country_code': phoneCountryCode,
      'email': email,
      'password': password,
      'device_udid': await deviceUdid(),
    });
  }

  /// `POST /password/change` (Settings → Change Password). The new password
  /// must be at least 8 characters and differ from the old one. Other phones
  /// are signed out; this one stays signed in.
  static Future<ApiResponse> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return ApiFun.post(ApiConstants.passwordChange, {
      'current_password': currentPassword,
      'password': newPassword,
      'password_confirmation': newPassword,
    });
  }

  /// `POST /logout`: revokes the current token. [pushToken] stops this phone
  /// ringing for the account; it is sent only when known (push isn't set up
  /// yet, so it is empty for now).
  static Future<ApiResponse> logout({required String pushToken}) {
    return ApiFun.post(ApiConstants.logout, {
      if (pushToken.isNotEmpty) 'push_token': pushToken,
    });
  }

  /// `DELETE /account` with the user's [password]: permanently deletes the
  /// account, contacts, alerts, photos and videos, calls and push tokens, and
  /// cancels a card subscription (required by the Play Store). Only when that
  /// succeeds, everything stored on the phone is cleared (as on log out).
  /// A wrong password answers 422 with the error under `password`.
  static Future<ApiResponse> deleteAccount({required String password}) async {
    final response = await ApiFun.delete(ApiConstants.account, {
      'password': password,
    });
    if (response.isSuccess) {
      await FakeCallCoordinator.instance.cancel();
      await LiveLocationService.instance.clearAlert();
      await PushService.instance.signOut();
      await HiveService.clearAll();
    }
    return response;
  }

  /// Logs out on the server and, only when that succeeds, clears everything
  /// stored on the phone (token, settings, pending scheduled call) except the
  /// onboarding flag.
  static Future<ApiResponse> logoutAndClear() async {
    // Before the token is revoked, so the server can still stop sharing.
    await LiveLocationService.instance.stopForLogout();
    final response = await logout(pushToken: HiveService.pushToken);
    if (response.isSuccess) {
      await FakeCallCoordinator.instance.cancel();
      await PushService.instance.signOut();
      await HiveService.clearAll();
    }
    return response;
  }
}
