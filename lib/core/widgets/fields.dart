import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../network/app_failure.dart';

final DateFormat kDisplayDate = DateFormat('dd-MM-yyyy');

String displayDate(DateTime? d) => d == null ? '' : kDisplayDate.format(d);

/// Upper-cases input (GSTIN, PAN, IFSC).
class UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// Allows digits with up to [places] decimals.
class DecimalFormatter extends TextInputFormatter {
  DecimalFormatter(this.places, {this.allowNegative = false});
  final int places;
  final bool allowNegative;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final pattern = RegExp('^${allowNegative ? '-?' : ''}\\d*${places > 0 ? '(\\.\\d{0,$places})?' : ''}\$');
    return pattern.hasMatch(newValue.text) ? newValue : oldValue;
  }
}

/// Standard text field with label, required marker and server error support.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.validator,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.maxLength,
    this.upperCase = false,
    this.capitalizeWords = false,
    this.serverError,
    this.hint,
    this.prefixText,
    this.suffixText,
    this.readOnly = false,
    this.onChanged,
    this.obscureText = false,
    this.autofillHints,
    this.suffixIcon,
    this.textInputAction,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final int? maxLength;
  final bool upperCase;
  final bool capitalizeWords;
  final String? serverError;
  final String? hint;
  final String? prefixText;
  final String? suffixText;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final Widget? suffixIcon;
  final TextInputAction? textInputAction;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        readOnly: readOnly,
        obscureText: obscureText,
        autofillHints: autofillHints,
        keyboardType: keyboardType ?? (maxLines > 1 ? TextInputType.multiline : null),
        textInputAction: textInputAction,
        maxLines: obscureText ? 1 : maxLines,
        maxLength: maxLength,
        onChanged: onChanged,
        textCapitalization: capitalizeWords ? TextCapitalization.words : TextCapitalization.none,
        inputFormatters: [if (upperCase) UpperCaseFormatter(), ...?inputFormatters],
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          errorText: serverError,
          prefixText: prefixText,
          suffixText: suffixText,
          suffixIcon: suffixIcon,
          counterText: '',
        ),
        validator: (v) {
          if (required && (v == null || v.trim().isEmpty)) return '$label is required';
          return validator?.call(v);
        },
      ),
    );
  }
}

/// Money / quantity field (decimal keyboard, limited decimals).
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    this.places = 2,
    this.required = false,
    this.validator,
    this.serverError,
    this.onChanged,
    this.prefixText,
    this.suffixText,
    this.allowNegative = false,
    this.dense = false,
  });

  final TextEditingController controller;
  final String label;
  final int places;
  final bool required;
  final String? Function(String?)? validator;
  final String? serverError;
  final ValueChanged<String>? onChanged;
  final String? prefixText;
  final String? suffixText;
  final bool allowNegative;
  final bool dense;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: dense ? 0 : 6),
    child: TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: places > 0, signed: allowNegative),
      inputFormatters: [DecimalFormatter(places, allowNegative: allowNegative)],
      onChanged: onChanged,
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        errorText: serverError,
        prefixText: prefixText,
        suffixText: suffixText,
      ),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) return 'Required';
        return validator?.call(v);
      },
    ),
  );
}

/// Read-only field that opens a date picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.required = false,
    this.serverError,
    this.clearable = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool required;
  final String? serverError;
  final bool clearable;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: firstDate ?? DateTime(2000),
            lastDate: lastDate ?? DateTime(2100),
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
            errorText: serverError,
            suffixIcon: clearable && value != null
                ? IconButton(icon: const Icon(Icons.clear), onPressed: () => onChanged(null))
                : const Icon(Icons.calendar_today, size: 18),
          ),
          child: Text(value == null ? '' : displayDate(value)),
        ),
      ),
    );
  }
}

/// Simple dropdown field.
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    this.required = false,
    this.serverError,
    this.helper,
  });

  final String label;
  final T? value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T?>? onChanged;
  final bool required;
  final String? serverError;
  final String? helper;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DropdownButtonFormField<T>(
      key: ValueKey(value),
      initialValue: items.contains(value) ? value : null,
      isExpanded: true,
      items: [
        for (final i in items)
          DropdownMenuItem(
            value: i,
            child: Text(itemLabel(i), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
      decoration: InputDecoration(labelText: required ? '$label *' : label, errorText: serverError, helperText: helper),
      validator: (v) => required && v == null ? '$label is required' : null,
    ),
  );
}

/// Section header inside forms and detail screens.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Label/value row for detail screens.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String? value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ),
          Expanded(
            child: Text(value!, style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null),
          ),
        ],
      ),
    );
  }
}

/// Tracks 422 field errors for a form.
class ServerErrors {
  Map<String, List<String>> _errors = {};

  String? operator [](String field) {
    final l = _errors[field];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  void clear() => _errors = {};

  /// Stores field errors when [error] is a validation failure; returns its message.
  String apply(Object error) {
    final f = mapError(error);
    _errors = f is ValidationFailure ? f.fieldErrors : {};
    return f.message;
  }
}
