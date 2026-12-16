/// Form validators. Each returns an error message, or null when valid, so
/// they plug directly into a form field's `validator`.
class Validators {
  const Validators._();

  static final RegExp _nameRegExp = RegExp(r"^[a-zA-Z][a-zA-Z '\-]*$");
  static final RegExp _emailRegExp = RegExp(
    r'^[\w.+\-]+@[a-zA-Z\d\-]+(\.[a-zA-Z\d\-]+)*\.[a-zA-Z]{2,}$',
  );
  static final RegExp _digitsRegExp = RegExp(r'^\d+$');
  static final RegExp _letterRegExp = RegExp(r'[a-zA-Z]');
  static final RegExp _numberRegExp = RegExp(r'\d');

  static const int minPasswordLength = 8;
  static const int minPhoneLength = 7;
  static const int maxPhoneLength = 15;
  static const int maxFakeCallerNameLength = 60;

  static String? required(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return '$fieldName is required';
    return null;
  }

  /// For dropdowns and other non-text selections.
  static String? selection(Object? value, String fieldName) {
    return value == null ? 'Please select your $fieldName' : null;
  }

  static String? name(String? value, String fieldName) {
    final error = required(value, fieldName);
    if (error != null) return error;
    final name = value!.trim();
    if (name.length < 2) return '$fieldName must be at least 2 characters';
    if (!_nameRegExp.hasMatch(name)) return 'Enter a valid $fieldName';
    return null;
  }

  /// Letters (plus spaces, apostrophes and hyphens), up to 60 characters,
  /// matching the API's limit for the fake caller's name.
  static String? fakeCallerName(String? value) {
    final error = required(value, 'Name');
    if (error != null) return error;
    final name = value!.trim();
    if (name.length > maxFakeCallerNameLength) {
      return 'Name must be at most $maxFakeCallerNameLength characters';
    }
    if (!_nameRegExp.hasMatch(name)) return 'Name can only contain letters';
    return null;
  }

  /// The 6-digit code sent by SMS (phone confirmation, password reset).
  static String? otp(String? value) {
    final error = required(value, 'Code');
    if (error != null) return error;
    final code = value!.trim();
    if (code.length != 6 || !_digitsRegExp.hasMatch(code)) {
      return 'Enter the 6-digit code';
    }
    return null;
  }

  static String? email(String? value) {
    final error = required(value, 'Email');
    if (error != null) return error;
    if (!_emailRegExp.hasMatch(value!.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Local number without the country code (digits only, 7–15 long).
  static String? phone(String? value) {
    final error = required(value, 'Phone number');
    if (error != null) return error;
    final phone = value!.trim();
    if (!_digitsRegExp.hasMatch(phone) ||
        phone.length < minPhoneLength ||
        phone.length > maxPhoneLength) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  static String? emailOrPhone(String? value) {
    final error = required(value, 'Email or phone number');
    if (error != null) return error;
    final input = value!.trim();
    if (email(input) == null || phone(input) == null) return null;
    return 'Enter a valid email or phone number';
  }

  /// Rules for creating a new password.
  static String? newPassword(String? value) {
    final error = required(value, 'Password');
    if (error != null) return error;
    if (value!.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters';
    }
    if (!_letterRegExp.hasMatch(value) || !_numberRegExp.hasMatch(value)) {
      return 'Password must contain letters and numbers';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    final error = required(value, 'Confirm password');
    if (error != null) return error;
    if (value != password) return 'Passwords do not match';
    return null;
  }
}
