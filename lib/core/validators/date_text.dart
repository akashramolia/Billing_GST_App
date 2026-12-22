import 'package:flutter/services.dart';

/// Reads a date typed day first, as in India (APP-UI-05). Same formats as the web
/// (`DateInput::parse` in the web repo):
///  - `05-01-2026`, `5/1/2026`, `05.01.2026`, `5 1 2026`
///  - two digit year: `05-01-26` is 2026
///  - digits only: `05012026` or `050126`
///  - day and month only: `5-1` is that day in [today]'s year
/// Returns null when the text is not a real calendar date.
DateTime? parseTypedDate(String text, {DateTime? today}) {
  final t = text.trim();
  if (t.isEmpty) return null;

  if (RegExp(r'^\d{8}$').hasMatch(t)) {
    return _build(int.parse(t.substring(4, 8)), int.parse(t.substring(2, 4)), int.parse(t.substring(0, 2)));
  }
  if (RegExp(r'^\d{6}$').hasMatch(t)) {
    return _build(2000 + int.parse(t.substring(4, 6)), int.parse(t.substring(2, 4)), int.parse(t.substring(0, 2)));
  }
  final m = RegExp(r'^(\d{1,2})[-/. ](\d{1,2})(?:[-/. ](\d{2}|\d{4}))?$').firstMatch(t);
  if (m == null) return null;
  final y = m.group(3);
  final year = y == null ? (today ?? DateTime.now()).year : (y.length == 2 ? 2000 + int.parse(y) : int.parse(y));
  return _build(year, int.parse(m.group(2)!), int.parse(m.group(1)!));
}

DateTime? _build(int year, int month, int day) {
  if (year < 1900 || year > 2199 || month < 1 || month > 12 || day < 1) return null;
  final d = DateTime(year, month, day);
  return d.year == year && d.month == month && d.day == day ? d : null;
}

/// Lets only digits and `-` `/` `.` through, at most 10 characters, and adds the
/// dashes while the user types digits only: `0501` shows as `05-01`.
class DateTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text.replaceAll(RegExp(r'[^0-9\-/.]'), '');
    final typingForward = text.length > oldValue.text.length;
    if (typingForward && RegExp(r'^\d{2}$|^\d{2}-\d{2}$').hasMatch(text)) {
      text = '$text-';
    }
    if (text.length > 10) text = text.substring(0, 10);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
