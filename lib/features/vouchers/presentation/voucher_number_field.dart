import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/fields.dart';
import '../data/voucher.dart';

/// Bill / voucher number: automatic when left empty on a new voucher, and can be changed on an edit (APP-SAL-13).
/// The server checks that it is not already used.
class VoucherNumberField extends StatelessWidget {
  const VoucherNumberField({
    super.key,
    required this.controller,
    required this.type,
    required this.isEdit,
    this.original,
    this.serverError,
    this.onChanged,
  });
  final TextEditingController controller;
  final VoucherType type;
  final bool isEdit;

  /// The number the voucher has now.
  final String? original;
  final String? serverError;
  final ValueChanged<String>? onChanged;

  /// Sales bills and credit notes: at most 16 letters, digits, / and - (GST Rule 46).
  static final _gst = RegExp(r'^[A-Za-z0-9/\-]{1,16}$');

  bool get _gstRule => type == VoucherType.sales || type == VoucherType.creditNote;

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: controller,
    label: type == VoucherType.sales ? 'Bill no.' : 'Voucher no.',
    hint: isEdit ? null : 'Automatic. Type one to set your own.',
    required: isEdit,
    inputFormatters: [LengthLimitingTextInputFormatter(40)],
    validator: (v) {
      final s = v?.trim() ?? '';
      // An older number that is left as it is stays valid; the server only checks a changed one.
      if (s.isEmpty || !_gstRule || (isEdit && s == original)) return null;
      return _gst.hasMatch(s) ? null : 'At most 16 letters, digits, / and - (GST rule)';
    },
    serverError: serverError,
    onChanged: onChanged,
  );
}
