import '../Data/core/api_constants.dart';
import '../Data/core/api_functions.dart';
import '../Data/models/payment_method_model.dart';

/// The one card kept with Square for automatic renewal. The card itself is
/// stored by Square, never in the app: the app only sends Square's one-time
/// `source_id` and shows the masked details.
class PaymentMethodService {
  const PaymentMethodService._();

  /// Square's card id on our server; there is only ever one.
  static const String cardId = 'card';

  /// `GET /payment-methods`: the saved card, or null when there is none (or
  /// the call failed; check [ApiResponse.isSuccess]).
  static Future<(PaymentMethodModel?, ApiResponse)> fetchCard() async {
    final response = await ApiFun.get(ApiConstants.paymentMethods);
    if (!response.isSuccess) return (null, response);
    return (_cardFrom(response.data), response);
  }

  /// `POST /payment-methods` with a new `source_id` from Square's card form:
  /// adds the card, or replaces the saved one ("update card").
  static Future<ApiResponse> saveCard(
    String sourceId, {
    String? verificationToken,
  }) {
    return ApiFun.post(ApiConstants.paymentMethods, {
      'source_id': sourceId,
      'verification_token': ?verificationToken,
    });
  }

  /// `DELETE /payment-methods/card`: removes the card, which also turns
  /// automatic renewal off.
  static Future<ApiResponse> removeCard() {
    return ApiFun.delete(ApiConstants.paymentMethod(cardId));
  }

  /// The guide doesn't show the exact answer yet, so accept a list, a
  /// wrapper object or the card itself.
  static PaymentMethodModel? _cardFrom(dynamic data) {
    Map<String, dynamic>? raw;
    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      raw = data.first;
    } else if (data is Map<String, dynamic>) {
      final list = data['payment_methods'] ?? data['data'];
      final single = data['payment_method'] ?? data['card'];
      if (list is List &&
          list.isNotEmpty &&
          list.first is Map<String, dynamic>) {
        raw = list.first;
      } else if (single is Map<String, dynamic>) {
        raw = single;
      } else if (data.containsKey('last4')) {
        raw = data;
      }
    }
    if (raw == null) return null;
    final card = PaymentMethodModel.fromJson(raw);
    return card.last4.isEmpty ? null : card;
  }
}
