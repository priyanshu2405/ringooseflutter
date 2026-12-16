import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import '../../Utils/validators.dart';
import 'labeled_field.dart';

/// Labeled phone number field with a country picker (round flag, dial code
/// and chevron) on the left. Tapping the country opens a searchable list.
///
/// [countryLocked]: only [initialCountryCode] can be used: the picker does
/// not open and shows no chevron (emergency contacts must be from the
/// user's own country).
class AppPhoneField extends StatelessWidget {
  const AppPhoneField({
    super.key,
    this.label = 'Phone Number',
    this.hint = 'Enter Phone Number',
    this.controller,
    this.initialCountryCode = 'CA',
    this.onCountryChanged,
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.countryLocked = false,
    this.helperText,
    this.fieldKey,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;

  /// ISO country code, e.g. 'CA', 'US', 'IN'.
  final String initialCountryCode;
  final ValueChanged<CountryCode>? onCountryChanged;
  final TextInputAction textInputAction;
  final FormFieldValidator<String>? validator;
  final bool countryLocked;

  /// A line under the field, e.g. why the country cannot be changed.
  final String? helperText;

  /// To validate this field on its own.
  final GlobalKey<FormFieldState<String>>? fieldKey;

  @override
  Widget build(BuildContext context) {
    final fontSize = LabeledField.inputFontSize;

    return LabeledField(
      label: label,
      child: TextFormField(
        key: fieldKey,
        controller: controller,
        keyboardType: TextInputType.phone,
        validator: validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(Validators.maxPhoneLength),
        ],
        textInputAction: textInputAction,
        style: TextStyle(fontSize: fontSize),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: fontSize),
          helperText: helperText,
          helperMaxLines: 3,
          errorMaxLines: 3,
          contentPadding: LabeledField.contentPadding,
          prefixIcon: _CountryPicker(
            key: ValueKey('$initialCountryCode-$countryLocked'),
            initialCountryCode: initialCountryCode,
            onChanged: onCountryChanged,
            locked: countryLocked,
          ),
        ),
      ),
    );
  }
}

class _CountryPicker extends StatelessWidget {
  const _CountryPicker({
    super.key,
    required this.initialCountryCode,
    this.onChanged,
    this.locked = false,
  });

  final String initialCountryCode;
  final ValueChanged<CountryCode>? onChanged;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    // The picker opens its list even when disabled if it has a builder, so
    // a locked country is just shown.
    if (locked) {
      CountryCode? country;
      try {
        country = CountryCode.fromCountryCode(initialCountryCode);
      } catch (_) {
        country = null;
      }
      return _SelectedCountry(country: country, showChevron: false);
    }

    final theme = Theme.of(context);

    return CountryCodePicker(
      initialSelection: initialCountryCode,
      favorite: const ['CA', 'US'],
      onChanged: onChanged,
      pickerStyle: PickerStyle.bottomSheet,
      backgroundColor: theme.colorScheme.surface,
      dialogBackgroundColor: theme.colorScheme.surface,
      dialogTextStyle: theme.textTheme.bodyMedium,
      searchStyle: theme.textTheme.bodyMedium,
      searchDecoration: const InputDecoration(
        hintText: 'Search country',
        prefixIcon: Icon(Icons.search),
      ),
      builder: (country) => _SelectedCountry(country: country),
    );
  }
}

class _SelectedCountry extends StatelessWidget {
  const _SelectedCountry({required this.country, this.showChevron = true});

  final CountryCode? country;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final flagSize = 6.5.w;
    final flagUri = country?.flagUri;

    return Padding(
      padding: EdgeInsets.only(left: 4.w, right: 3.w),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (flagUri != null)
            ClipOval(
              child: Image.asset(
                flagUri,
                package: 'country_code_picker',
                width: flagSize,
                height: flagSize,
                // Squeeze the whole 2:1 flag into the circle, as in the design.
                fit: BoxFit.fill,
              ),
            ),
          SizedBox(width: 3.w),
          Text(
            country?.dialCode ?? '',
            style: TextStyle(fontSize: LabeledField.inputFontSize),
          ),
          if (showChevron) ...[
            SizedBox(width: 1.5.w),
            const Icon(Icons.keyboard_arrow_down),
          ],
        ],
      ),
    );
  }
}
