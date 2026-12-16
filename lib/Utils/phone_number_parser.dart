import 'package:country_code_picker/country_code_picker.dart';

class ParsedPhone {
  final String countryCode; // ISO 2-letter country code e.g. 'IN', 'US'
  final String dialCode; // Dial code e.g. '+91', '+1'
  final String nationalNumber; // Phone number without country code

  const ParsedPhone({
    required this.countryCode,
    required this.dialCode,
    required this.nationalNumber,
  });
}

/// Helper function to parse raw phone numbers from phone contacts.
/// Extracts country code to set left dropdown, and strips dial code for textfield.
ParsedPhone parsePhoneNumber(
  String rawNumber, {
  String fallbackCountryCode = 'CA',
}) {
  String cleaned = rawNumber.trim();
  if (cleaned.isEmpty) {
    return ParsedPhone(
      countryCode: fallbackCountryCode,
      dialCode: '',
      nationalNumber: '',
    );
  }

  // Remove non-digit characters except leading '+'
  String digitsOnly = cleaned.replaceAll(RegExp(r'[^\d+]'), '');
  // "00 91 98765 43210": 00 is the international prefix, like '+'.
  if (digitsOnly.startsWith('00')) digitsOnly = '+${digitsOnly.substring(2)}';
  if (digitsOnly.startsWith('+')) {
    digitsOnly = '+${digitsOnly.substring(1).replaceAll('+', '')}';
  } else {
    digitsOnly = digitsOnly.replaceAll('+', '');
  }

  if (digitsOnly.startsWith('+')) {
    Map<String, String>? matchedCode;
    int maxDialLen = 0;

    for (final c in codes) {
      final dial = c['dial_code'];
      if (dial != null && digitsOnly.startsWith(dial)) {
        if (dial.length > maxDialLen) {
          maxDialLen = dial.length;
          matchedCode = c;
        }
      }
    }

    if (matchedCode != null) {
      final dialCode = matchedCode['dial_code']!;
      final countryIso = matchedCode['code'] ?? fallbackCountryCode;
      final nationalNumber = digitsOnly.substring(dialCode.length);
      return ParsedPhone(
        countryCode: countryIso,
        dialCode: dialCode,
        nationalNumber: nationalNumber,
      );
    }
  }

  // If no '+' prefix or match not found, handle local numbers
  String number = digitsOnly.replaceAll(RegExp(r'^\+'), '');
  if (number.startsWith('0') && number.length > 10) {
    number = number.substring(1);
  }

  return ParsedPhone(
    countryCode: fallbackCountryCode,
    dialCode: '',
    nationalNumber: number,
  );
}

/// Dial code for an ISO country code, e.g. `+1` for `CA`; empty if unknown.
String dialCodeFor(String isoCountryCode) {
  try {
    return CountryCode.fromCountryCode(isoCountryCode).dialCode ?? '';
  } catch (_) {
    return '';
  }
}

/// The country (ISO code, e.g. `IN`) of the user's registered phone number:
/// [country] from sign-up when [phone] starts with its dial code (or has
/// none), otherwise read from [phone] itself. Emergency contacts must be from
/// this country (the server checks it too).
String userPhoneCountry({
  String? country,
  String? phone,
  String fallback = 'CA',
}) {
  final iso = (country ?? '').trim().toUpperCase();
  final dial = iso.isEmpty ? '' : dialCodeFor(iso);
  final number = (phone ?? '').replaceAll(RegExp(r'[^\d+]'), '');
  if (dial.isNotEmpty && (!number.startsWith('+') || number.startsWith(dial))) {
    return iso;
  }
  if (number.startsWith('+')) {
    final parsed = parsePhoneNumber(number, fallbackCountryCode: fallback);
    if (parsed.dialCode.isNotEmpty) return parsed.countryCode;
  }
  return dial.isNotEmpty ? iso : fallback;
}
