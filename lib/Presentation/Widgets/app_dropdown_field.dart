import 'package:flutter/material.dart';

import 'labeled_field.dart';

/// Labeled dropdown. [itemLabel] converts an item to display text
/// (defaults to `toString()`).
class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.label,
    required this.hint,
    required this.items,
    required this.onChanged,
    this.value,
    this.itemLabel,
    this.validator,
  });

  final String label;
  final String hint;
  final List<T> items;
  final T? value;
  final ValueChanged<T?> onChanged;
  final String Function(T item)? itemLabel;
  final FormFieldValidator<T>? validator;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Start from the theme style: DropdownButton replaces (not merges) the
    // inherited text style, so a bare TextStyle would lose the Poppins font.
    final textStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: LabeledField.inputFontSize,
      color: colorScheme.onSurface,
    );

    return LabeledField(
      label: label,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        onChanged: onChanged,
        validator: validator,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        isExpanded: true,
        style: textStyle,
        hint: Text(hint, style: textStyle),
        icon: const Icon(Icons.keyboard_arrow_down),
        dropdownColor: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        decoration: InputDecoration(
          contentPadding: LabeledField.contentPadding,
        ),
        items: [
          for (final item in items)
            DropdownMenuItem<T>(
              value: item,
              child: Text(itemLabel?.call(item) ?? item.toString()),
            ),
        ],
      ),
    );
  }
}
