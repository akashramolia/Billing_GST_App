/// Input validators returning an error message or null.
/// Server validation is still authoritative.
class Validators {
  Validators._();

  static const _gstChars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static final _gstinPattern = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');
  static final _pan = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final _mobile = RegExp(r'^[6-9][0-9]{9}$');
  static final _pincode = RegExp(r'^[1-9][0-9]{5}$');
  static final _ifsc = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');
  static final _hsn = RegExp(r'^([0-9]{4}|[0-9]{6}|[0-9]{8})$');
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  /// GSTIN check character (mod-36 algorithm) for the first 14 chars.
  static String gstinCheckChar(String first14) {
    var sum = 0;
    for (var i = 0; i < 14; i++) {
      final value = _gstChars.indexOf(first14[i]);
      final factor = i.isEven ? 1 : 2;
      final product = value * factor;
      sum += product ~/ 36 + product % 36;
    }
    final check = (36 - sum % 36) % 36;
    return _gstChars[check];
  }

  static bool isValidGstin(String value) {
    final v = value.trim().toUpperCase();
    if (!_gstinPattern.hasMatch(v)) return false;
    return gstinCheckChar(v.substring(0, 14)) == v[14];
  }

  /// State code (first 2 digits) of a GSTIN.
  static String? gstinStateCode(String? gstin) {
    final v = gstin?.trim() ?? '';
    return v.length >= 2 ? v.substring(0, 2) : null;
  }

  /// PAN embedded in a GSTIN (chars 3–12).
  static String? panFromGstin(String? gstin) {
    final v = gstin?.trim().toUpperCase() ?? '';
    return v.length >= 12 ? v.substring(2, 12) : null;
  }

  static String? required(String? v, [String label = 'This field']) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  /// Optional GSTIN; when [stateCode] is given the prefix must match it.
  static String? gstin(String? v, {String? stateCode}) {
    if (v == null || v.trim().isEmpty) return null;
    final g = v.trim().toUpperCase();
    if (g.length != 15) return 'GSTIN must be 15 characters';
    if (!isValidGstin(g)) return 'Invalid GSTIN';
    if (stateCode != null && stateCode.isNotEmpty && g.substring(0, 2) != stateCode.padLeft(2, '0')) {
      return 'GSTIN does not match the selected state ($stateCode)';
    }
    return null;
  }

  static String? pan(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _pan.hasMatch(v.trim().toUpperCase()) ? null : 'Invalid PAN (e.g. ABCDE1234F)';
  }

  static String? mobile(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _mobile.hasMatch(v.trim()) ? null : 'Enter a valid 10-digit mobile number';
  }

  static String? pincode(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _pincode.hasMatch(v.trim()) ? null : 'Enter a valid 6-digit pincode';
  }

  static String? ifsc(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _ifsc.hasMatch(v.trim().toUpperCase()) ? null : 'Invalid IFSC (e.g. SBIN0001234)';
  }

  static String? hsn(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _hsn.hasMatch(v.trim()) ? null : 'HSN/SAC must be 4, 6 or 8 digits';
  }

  static String? email(String? v, {bool isRequired = false}) {
    if (v == null || v.trim().isEmpty) return isRequired ? 'Email is required' : null;
    return _email.hasMatch(v.trim()) ? null : 'Enter a valid email';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
      return 'Use letters and numbers';
    }
    return null;
  }

  /// Non-negative decimal amount.
  static String? amount(String? v, {bool isRequired = false, bool positive = false}) {
    final t = v?.trim().replaceAll(',', '') ?? '';
    if (t.isEmpty) return isRequired ? 'Amount is required' : null;
    final n = num.tryParse(t);
    if (n == null) return 'Enter a valid number';
    if (n < 0) return 'Cannot be negative';
    if (positive && n == 0) return 'Must be greater than zero';
    return null;
  }
}
