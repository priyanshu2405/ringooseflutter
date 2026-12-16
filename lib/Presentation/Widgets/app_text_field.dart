import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';

import 'labeled_field.dart';

/// Labeled text field. Set [isPassword] to hide the text and show an
/// eye icon that toggles visibility.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.hint,
    this.controller,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.isPassword = false,
    this.validator,
    this.onChanged,
    this.fieldKey,
    this.inputFormatters,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final bool isPassword;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;

  /// Key for the inner form field, e.g. to re-validate it from outside.
  final GlobalKey<FormFieldState<String>>? fieldKey;

  /// e.g. digits only for a verification code.
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscureText = widget.isPassword;

  @override
  Widget build(BuildContext context) {
    final fontSize = LabeledField.inputFontSize;

    return LabeledField(
      label: widget.label,
      child: TextFormField(
        key: widget.fieldKey,
        controller: widget.controller,
        onChanged: widget.onChanged,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        obscureText: _obscureText,
        validator: widget.validator,
        inputFormatters: widget.inputFormatters,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        style: TextStyle(fontSize: fontSize),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(fontSize: fontSize),
          contentPadding: LabeledField.contentPadding,
          suffixIcon: widget.isPassword
              ? Padding(
                  padding: EdgeInsets.only(right: 3.w),
                  child: IconButton(
                    icon: Icon(
                      _obscureText ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setState(() => _obscureText = !_obscureText),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
