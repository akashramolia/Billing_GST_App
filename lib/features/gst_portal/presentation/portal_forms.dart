import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../data/gst_portal.dart';

/// Frame of the small forms of module 28: title, fields, one save button and the server's field errors.
mixin _SheetForm<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final form = GlobalKey<FormState>();
  final errors = ServerErrors();
  bool saving = false;

  GstPortalRepository get repo => ref.read(gstPortalRepositoryProvider);

  Future<void> submit(Future<void> Function() action) async {
    errors.clear();
    if (!form.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, errors.apply(e), error: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget sheet({required String title, required List<Widget> children, required VoidCallback onSave, String? save}) =>
      Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: form,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              ...children,
              const SizedBox(height: 12),
              FilledButton(onPressed: saving ? null : onSave, child: Text(save ?? 'Save')),
            ],
          ),
        ),
      );
}

String? _orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

/// Transport details of one bill for its e-way bill.
class TransportForm extends ConsumerStatefulWidget {
  const TransportForm({super.key, required this.bill});
  final PortalBill bill;
  @override
  ConsumerState<TransportForm> createState() => _TransportFormState();
}

class _TransportFormState extends ConsumerState<TransportForm> with _SheetForm {
  late final TransportDetails _t = widget.bill.transport ?? const TransportDetails(id: 0);
  late int _mode = _t.mode;
  late String _vehicleType = _t.vehicleType;
  late int? _subType = kChallanTypes.containsKey(_t.subType) ? _t.subType : null;
  late DateTime? _docDate = _t.docDate;
  late final _distance = TextEditingController(text: _t.id == 0 ? '' : '${_t.distanceKm}');
  late final _vehicle = TextEditingController(text: _t.vehicleNo ?? '');
  late final _transporterId = TextEditingController(text: _t.transporterId ?? '');
  late final _transporter = TextEditingController(text: _t.transporterName ?? '');
  late final _docNo = TextEditingController(text: _t.docNo ?? '');
  late final _subText = TextEditingController(text: _t.subTypeText ?? '');

  bool get _road => _mode == 1;
  bool get _challan => widget.bill.voucherType == 'delivery_challan';

  @override
  void dispose() {
    for (final c in [_distance, _vehicle, _transporterId, _transporter, _docNo, _subText]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() => submit(
    () => repo.saveTransport(widget.bill.voucherId, {
      'transport_mode': _mode,
      'distance_km': int.tryParse(_distance.text.trim()) ?? 0,
      'vehicle_no': _road ? _orNull(_vehicle) : null,
      'vehicle_type': _road ? _vehicleType : null,
      'transporter_id': _orNull(_transporterId),
      'transporter_name': _orNull(_transporter),
      'transport_doc_no': _orNull(_docNo),
      'transport_doc_date': _docDate == null ? null : apiDate(_docDate!),
      if (_challan) ...{'sub_type': _subType, 'sub_type_text': _subType == 8 ? _orNull(_subText) : null},
    }),
  );

  @override
  Widget build(BuildContext context) => sheet(
    title: 'Transport of ${widget.bill.number}',
    onSave: _save,
    children: [
      if (_challan) ...[
        AppDropdown<int>(
          label: 'Reason of the movement',
          required: true,
          value: _subType,
          items: kChallanTypes.keys.toList(),
          itemLabel: (k) => kChallanTypes[k]!,
          onChanged: (v) => setState(() => _subType = v),
          serverError: errors['sub_type'],
        ),
        if (_subType == 8) AppTextField(controller: _subText, label: 'Describe it', required: true, maxLength: 20),
      ],
      AppDropdown<int>(
        label: 'Transport by',
        value: _mode,
        items: kTransportModes.keys.toList(),
        itemLabel: (k) => kTransportModes[k]!,
        onChanged: (v) => setState(() => _mode = v ?? _mode),
        serverError: errors['transport_mode'],
      ),
      NumberField(
        controller: _distance,
        label: 'Distance (km)',
        places: 0,
        required: true,
        serverError: errors['distance_km'],
      ),
      if (_road) ...[
        AppTextField(controller: _vehicle, label: 'Vehicle no.', upperCase: true, serverError: errors['vehicle_no']),
        AppDropdown<String>(
          label: 'Vehicle type',
          value: _vehicleType,
          items: kVehicleTypes.keys.toList(),
          itemLabel: (k) => kVehicleTypes[k]!,
          onChanged: (v) => setState(() => _vehicleType = v ?? _vehicleType),
        ),
      ],
      AppTextField(controller: _transporter, label: 'Transporter name', maxLength: 100),
      AppTextField(
        controller: _transporterId,
        label: 'Transporter GSTIN / ID',
        upperCase: true,
        serverError: errors['transporter_id'],
      ),
      AppTextField(
        controller: _docNo,
        label: _road ? 'Transport document no.' : 'Transport document no. (RR / airway bill / bill of lading)',
        maxLength: 15,
        serverError: errors['transport_doc_no'],
      ),
      DateField(
        label: 'Transport document date',
        value: _docDate,
        clearable: true,
        onChanged: (d) => setState(() => _docDate = d),
        serverError: errors['transport_doc_date'],
      ),
    ],
  );
}

/// The date the portal shows; null when it is today, so the server uses the time now.
DateTime? _madeAt(DateTime d) {
  final n = DateTime.now();
  return d.year == n.year && d.month == n.month && d.day == n.day ? null : d;
}

/// The 12-digit number the e-way bill portal gave.
class EwayNumberForm extends ConsumerStatefulWidget {
  const EwayNumberForm({super.key, required this.bill});
  final PortalBill bill;
  @override
  ConsumerState<EwayNumberForm> createState() => _EwayNumberFormState();
}

class _EwayNumberFormState extends ConsumerState<EwayNumberForm> with _SheetForm {
  final _number = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => sheet(
    title: 'E-way bill of ${widget.bill.number}',
    onSave: () =>
        submit(() => repo.saveEwayNumber(widget.bill.transport!.id, _number.text.trim(), madeAt: _madeAt(_date))),
    children: [
      AppTextField(
        controller: _number,
        label: 'E-way bill number',
        required: true,
        keyboardType: TextInputType.number,
        validator: (v) =>
            (v ?? '').replaceAll(RegExp(r'\D'), '').length == 12 ? null : 'An e-way bill number has 12 digits',
        serverError: errors['number'],
      ),
      DateField(
        label: 'Made on',
        required: true,
        value: _date,
        lastDate: DateTime.now(),
        onChanged: (d) => setState(() => _date = d ?? _date),
        serverError: errors['generated_at'],
      ),
    ],
  );
}

/// IRN and acknowledgement of one e-invoice.
class IrnForm extends ConsumerStatefulWidget {
  const IrnForm({super.key, required this.bill});
  final PortalBill bill;
  @override
  ConsumerState<IrnForm> createState() => _IrnFormState();
}

class _IrnFormState extends ConsumerState<IrnForm> with _SheetForm {
  final _irn = TextEditingController();
  final _ack = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _irn.dispose();
    _ack.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => sheet(
    title: 'IRN of ${widget.bill.number}',
    onSave: () => submit(
      () => repo.saveIrn(widget.bill.voucherId, irn: _irn.text.trim(), ackNo: _orNull(_ack), ackAt: _madeAt(_date)),
    ),
    children: [
      AppTextField(
        controller: _irn,
        label: 'IRN (64 letters and digits)',
        required: true,
        maxLines: 2,
        validator: (v) => (v ?? '').trim().length == 64 ? null : 'An IRN has 64 letters and digits',
        serverError: errors['irn'],
      ),
      AppTextField(controller: _ack, label: 'Acknowledgement no.', keyboardType: TextInputType.number, maxLength: 20),
      DateField(
        label: 'Acknowledged on',
        required: true,
        value: _date,
        lastDate: DateTime.now(),
        onChanged: (d) => setState(() => _date = d ?? _date),
        serverError: errors['ack_at'],
      ),
      Text(
        'The signed QR code comes only with the portal\'s answer file. Typed by hand, the bill prints without it.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

/// Marks an e-way bill or e-invoice as cancelled, after it was cancelled on the portal.
class PortalCancelForm extends ConsumerStatefulWidget {
  const PortalCancelForm({super.key, required this.portal, required this.bill});
  final GstPortal portal;
  final PortalBill bill;
  @override
  ConsumerState<PortalCancelForm> createState() => _PortalCancelFormState();
}

class _PortalCancelFormState extends ConsumerState<PortalCancelForm> with _SheetForm {
  final _note = TextEditingController();
  int? _reason;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => sheet(
    title: 'Cancel ${widget.portal.label.toLowerCase()} of ${widget.bill.number}',
    save: 'Cancelled on the portal, save it here',
    onSave: () => submit(() => repo.cancel(widget.portal, widget.bill.recordId!, _reason!, _orNull(_note))),
    children: [
      AppDropdown<int>(
        label: 'Reason',
        required: true,
        value: _reason,
        items: kPortalCancelReasons.keys.toList(),
        itemLabel: (k) => kPortalCancelReasons[k]!,
        onChanged: (v) => setState(() => _reason = v),
        serverError: errors['reason'],
      ),
      AppTextField(controller: _note, label: 'Note', maxLength: 100, serverError: errors['note']),
    ],
  );
}
