import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../context/app_context.dart';
import '../network/api_client.dart';
import '../network/json.dart';
import '../validators/validators.dart';
import '../widgets/states.dart';

/// Public registration details of a GSTIN, fetched by the server (web T-222).
class GstinDetails {
  const GstinDetails({
    required this.gstin,
    this.name,
    this.legalName,
    this.status,
    this.isActive = true,
    this.address,
    this.city,
    this.pincode,
    this.stateId,
    this.pan,
  });

  final String gstin;

  /// Trade name, else legal name.
  final String? name;
  final String? legalName;
  final String? status;
  final bool isActive;
  final String? address;
  final String? city;
  final String? pincode;
  final int? stateId;
  final String? pan;

  factory GstinDetails.fromJson(Map<String, dynamic> j) => GstinDetails(
    gstin: j.str('gstin'),
    name: j.strOrNull('name'),
    legalName: j.strOrNull('legal_name'),
    status: j.strOrNull('status'),
    isActive: j.boolOf('is_active', true),
    address: j.strOrNull('address'),
    city: j.strOrNull('city'),
    pincode: j.strOrNull('pincode'),
    stateId: j.intOrNull('state_id'),
    pan: j.strOrNull('pan'),
  );

  /// Fills the form's text fields. The name is filled only when it is empty, and a detail the
  /// service did not return leaves what is already typed.
  void fillInto({
    required TextEditingController nameField,
    required TextEditingController addressField,
    required TextEditingController cityField,
    required TextEditingController pincodeField,
    required TextEditingController panField,
  }) {
    if (nameField.text.trim().isEmpty) nameField.text = name ?? '';
    addressField.text = address ?? addressField.text;
    cityField.text = city ?? cityField.text;
    pincodeField.text = pincode ?? pincodeField.text;
    panField.text = pan ?? panField.text;
  }

  String get message {
    final legal = legalName == null ? '' : ' Legal name: $legalName.';
    return isActive
        ? 'Details filled.$legal Check them before saving.'
        : 'This GSTIN is not active ($status).$legal Check with the party before billing.';
  }
}

/// Whether the server can fetch details. Any error (offline, older server) just hides the button.
final gstinLookupAvailableProvider = FutureProvider.autoDispose<bool>((ref) async {
  try {
    final data = await ref
        .watch(apiClientProvider)
        .getData('/tools/fetch-gstin', query: {'company_id': ?ref.watch(openCompanyIdProvider)});
    return data.boolOf('available');
  } catch (_) {
    return false;
  }
});

/// "Fetch" button inside a GSTIN field. Hidden until the platform admin has set the lookup up.
class GstinFetchButton extends ConsumerStatefulWidget {
  const GstinFetchButton({super.key, required this.gstin, required this.onFetched});
  final TextEditingController gstin;
  final ValueChanged<GstinDetails> onFetched;

  @override
  ConsumerState<GstinFetchButton> createState() => _GstinFetchButtonState();
}

class _GstinFetchButtonState extends ConsumerState<GstinFetchButton> {
  bool _busy = false;

  Future<void> _fetch() async {
    final gstin = widget.gstin.text.trim().toUpperCase();
    final problem = gstin.isEmpty ? 'Enter the GSTIN first' : Validators.gstin(gstin);
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final data = await ref
          .read(apiClientProvider)
          .postData('/tools/fetch-gstin', data: {'gstin': gstin, 'company_id': ?ref.read(openCompanyIdProvider)});
      // Ignore an answer for a number that was changed while waiting.
      if (!mounted || widget.gstin.text.trim().toUpperCase() != gstin) return;
      final details = GstinDetails.fromJson(data);
      widget.onFetched(details);
      showSnack(context, details.message, error: !details.isActive);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(gstinLookupAvailableProvider).value != true) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: TextButton.icon(
        onPressed: _busy ? null : _fetch,
        icon: _busy
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.search, size: 18),
        label: const Text('Fetch'),
      ),
    );
  }
}
