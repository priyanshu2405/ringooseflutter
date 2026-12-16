import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/emergency_contact_model.dart';

/// API calls for the user's emergency contacts (at most 3).
///
/// Adding or editing needs a confirmed account (403 `verification_required`);
/// listing and removing do not. SMS and WhatsApp need a paid plan (a
/// free-trial user can only choose `email`; others answer 403
/// `upgrade_required`). A channel switched off on the server (WhatsApp until
/// the client's account is approved) answers 422 `channel_unavailable`. A
/// fourth contact answers 422 `contact_limit_reached`; the same phone or
/// email twice answers 422 `duplicate_contact`.
class EmergencyContactService {
  const EmergencyContactService._();

  /// Alert channels, sent as `channels` (any combination).
  static const String alertSms = 'sms';
  static const String alertEmail = 'email';
  static const String alertWhatsapp = 'whatsapp';

  /// `GET /emergency-contacts`: the user's contacts, ordered by name. The
  /// list is null when the call fails.
  static Future<(List<EmergencyContactModel>?, ApiResponse)>
  fetchContacts() async {
    final response = await ApiFun.get(ApiConstants.emergencyContacts);
    final data = response.data;
    if (response.isSuccess && data is List) {
      final contacts = data
          .whereType<Map<String, dynamic>>()
          .map(EmergencyContactModel.fromJson)
          .toList();
      return (contacts, response);
    }
    return (null, response);
  }

  /// `POST /emergency-contacts`. [channels] is any combination of
  /// [alertSms], [alertEmail] and [alertWhatsapp]; email needs an
  /// email address, SMS and WhatsApp need a phone number.
  /// 201: the contact plus `verification_sent`. The contact is null when the
  /// call fails.
  static Future<(EmergencyContactModel?, ApiResponse)> createContact({
    required String name,
    required String email,
    required String phone,
    required String phoneCountryCode,
    required List<String> channels,
  }) async {
    final response = await ApiFun.post(
      ApiConstants.emergencyContacts,
      _body(name, email, phone, phoneCountryCode, channels),
    );
    return (_contactFrom(response), response);
  }

  /// `PUT /emergency-contacts/{id}`: same fields as adding (name every time).
  /// Changing the email or phone sends a new confirmation. 200: the contact
  /// plus `verification_sent`.
  static Future<(EmergencyContactModel?, ApiResponse)> updateContact({
    required int id,
    required String name,
    required String email,
    required String phone,
    required String phoneCountryCode,
    required List<String> channels,
  }) async {
    final response = await ApiFun.put(
      ApiConstants.emergencyContact(id),
      _body(name, email, phone, phoneCountryCode, channels),
    );
    return (_contactFrom(response), response);
  }

  static EmergencyContactModel? _contactFrom(ApiResponse response) {
    final data = response.data;
    if (response.isSuccess && data is Map<String, dynamic>) {
      return EmergencyContactModel.fromJson(data);
    }
    return null;
  }

  /// `DELETE /emergency-contacts/{id}`: removes the contact and frees a slot.
  static Future<ApiResponse> deleteContact(int id) {
    return ApiFun.delete(ApiConstants.emergencyContact(id));
  }

  /// `channel` values for [resendVerification] (which address to confirm).
  /// Phone covers both SMS and WhatsApp.
  static const String channelEmail = 'email';
  static const String channelPhone = 'phone';

  /// `POST /emergency-contacts/{id}/verification`: sends the contact's
  /// confirmation link again for one [channel] ([channelEmail] or
  /// [channelPhone]). Answers `{ "message": "Confirmation sent.", "sent":
  /// true }` or "Already confirmed."; 422 when the contact has no such
  /// address or number, 502 if it could not be sent. Limited to 6 a minute.
  static Future<ApiResponse> resendVerification({
    required int id,
    required String channel,
  }) {
    return ApiFun.post(ApiConstants.emergencyContactVerification(id), {
      'channel': channel,
    });
  }

  /// Empty email / phone are left out, since a contact may have just one.
  static Map<String, dynamic> _body(
    String name,
    String email,
    String phone,
    String phoneCountryCode,
    List<String> channels,
  ) {
    return {
      'name': name,
      if (email.isNotEmpty) 'email': email,
      if (phone.isNotEmpty) ...{
        'phone': phone,
        'phone_country_code': phoneCountryCode,
      },
      'channels': channels,
    };
  }
}
