import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'ui.dart';

import '../network/app_failure.dart';
import '../validators/date_text.dart';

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

/// Date field the user can type into (DD-MM-YYYY) or fill from the calendar button
/// (APP-UI-05). Short forms work too: `5/1/26`, `05012026`, `5-1` for this year.
/// [onChanged] gets a date only when the text is a real date inside
/// [firstDate]..[lastDate], or null when the box is emptied.
class DateField extends StatefulWidget {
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

  static const invalidMessage = 'Enter a real date as DD-MM-YYYY';

  @override
  State<DateField> createState() => _DateFieldState();
}

class _DateFieldState extends State<DateField> {
  late final TextEditingController _controller = TextEditingController(text: displayDate(widget.value));
  final FocusNode _focus = FocusNode();

  DateTime get _first => widget.firstDate ?? DateTime(2000);
  DateTime get _last => widget.lastDate ?? DateTime(2100);

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(DateField old) {
    super.didUpdateWidget(old);
    // A date set by the screen (default, picker, reset) shows in the box, unless the
    // box already says that date in another way.
    if (!_sameDay(widget.value, old.value) && !_sameDay(widget.value, parseTypedDate(_controller.text))) {
      _controller.text = displayDate(widget.value);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  static bool _sameDay(DateTime? a, DateTime? b) =>
      a == null || b == null ? a == b : a.year == b.year && a.month == b.month && a.day == b.day;

  bool _inRange(DateTime d) => !d.isBefore(DateUtils.dateOnly(_first)) && !d.isAfter(DateUtils.dateOnly(_last));

  void _onFocusChange() {
    // Leaving the box writes a typed short form out in full: 5/1/26 → 05-01-2026.
    // A box emptied on a screen that keeps its date (no clear button) shows that date again.
    if (_focus.hasFocus) return;
    final d = parseTypedDate(_controller.text);
    if (d != null && _inRange(d)) {
      _controller.text = displayDate(d);
    } else if (_controller.text.trim().isEmpty && !widget.clearable && widget.value != null) {
      _controller.text = displayDate(widget.value);
    }
  }

  void _onTextChanged(String text) {
    if (text.trim().isEmpty) {
      if (widget.value != null) widget.onChanged(null);
      return;
    }
    final d = parseTypedDate(text);
    if (d != null && _inRange(d) && !_sameDay(d, widget.value)) widget.onChanged(d);
  }

  String? _validate(String? text) {
    final t = text?.trim() ?? '';
    // An empty box is left to the screen and the server, as before typing was allowed.
    if (t.isEmpty) return null;
    final d = parseTypedDate(t);
    if (d == null) return DateField.invalidMessage;
    if (!_inRange(d)) return 'Pick a date from ${displayDate(_first)} to ${displayDate(_last)}';
    return null;
  }

  Future<void> _pick() async {
    final typed = parseTypedDate(_controller.text);
    var initial = typed ?? widget.value ?? DateTime.now();
    if (initial.isBefore(_first)) initial = _first;
    if (initial.isAfter(_last)) initial = _last;
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: _first, lastDate: _last);
    if (picked == null) return;
    _controller.text = displayDate(picked);
    widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final showClear = widget.clearable && _controller.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: _controller,
        focusNode: _focus,
        keyboardType: TextInputType.datetime,
        inputFormatters: [DateTextFormatter()],
        autovalidateMode: AutovalidateMode.onUnfocus,
        onChanged: (t) {
          _onTextChanged(t);
          if (widget.clearable) setState(() {});
        },
        validator: _validate,
        decoration: InputDecoration(
          labelText: widget.required ? '${widget.label} *' : widget.label,
          hintText: 'DD-MM-YYYY',
          errorText: widget.serverError,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showClear)
                IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _controller.clear();
                    setState(() {});
                    widget.onChanged(null);
                  },
                ),
              IconButton(
                tooltip: 'Pick from calendar',
                icon: const Icon(Icons.calendar_today, size: 18),
                onPressed: _pick,
              ),
            ],
          ),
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
  Widget build(BuildContext context) =>
      SectionTitle(title, trailing: trailing, padding: const EdgeInsets.fromLTRB(0, 16, 0, 6));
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
