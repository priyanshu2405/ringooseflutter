/// The one card kept with Square for renewals (`GET /payment-methods`), shown
/// masked. Its [id] is always `card`.
class PaymentMethodModel {
  const PaymentMethodModel({
    required this.id,
    required this.brand,
    required this.last4,
    this.expMonth,
    this.expYear,
    this.isDefault = true,
  });

  final String id;

  /// e.g. `VISA`, `MASTERCARD`.
  final String brand;
  final String last4;
  final int? expMonth;
  final int? expYear;
  final bool isDefault;

  /// e.g. "Visa •••• 4242".
  String get label => '${brandLabel(brand)} •••• $last4';

  /// e.g. "08/27", or empty when unknown.
  String get expiry {
    final month = expMonth;
    final year = expYear;
    if (month == null || year == null) return '';
    final yy = (year % 100).toString().padLeft(2, '0');
    return '${month.toString().padLeft(2, '0')}/$yy';
  }

  /// "VISA" / "visa" → "Visa", "AMERICAN_EXPRESS" → "American Express".
  static String brandLabel(String brand) {
    if (brand.isEmpty) return 'Card';
    return brand
        .toLowerCase()
        .split(RegExp(r'[_\s]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    int? toInt(dynamic value) =>
        value is num ? value.toInt() : int.tryParse('${value ?? ''}');
    return PaymentMethodModel(
      id: json['id']?.toString() ?? 'card',
      brand: (json['brand'] ?? json['card_brand'])?.toString() ?? '',
      last4: (json['last4'] ?? json['last_4'])?.toString() ?? '',
      expMonth: toInt(json['exp_month']),
      expYear: toInt(json['exp_year']),
      isDefault: json['is_default'] != false,
    );
  }
}
