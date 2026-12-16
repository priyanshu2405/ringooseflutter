/// Static option lists for form dropdowns.
class FormOptions {
  const FormOptions._();

  /// `age_group` values sent to `POST /register`.
  static const String ageGroupAdult = '18_plus';
  static const String ageGroupMinor = 'under_18';

  /// Age group choices, in display order.
  static const List<String> ageGroups = [ageGroupAdult, ageGroupMinor];

  /// Label shown for an `age_group` value.
  static String ageGroupLabel(String value) =>
      value == ageGroupMinor ? 'Under 18' : '18 or older';

  static const List<String> genders = [
    'Male',
    'Female',
    'Other',
    'Prefer not to say',
  ];
}
