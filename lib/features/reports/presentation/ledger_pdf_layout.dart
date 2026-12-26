import 'package:material_ui/material_ui.dart';

/// Ledger statement PDF layouts (web T-281, APP-RPT-12). `null` = the company default from Invoice design.
const kLedgerPdfLayouts = <(String, String)>[
  ('standard', 'Standard'),
  ('tally', 'Traditional'),
  ('miracle', 'Memo style'),
];

/// Name of a layout code, for the "Company default (…)" chip.
String ledgerPdfLayoutName(String? code) =>
    kLedgerPdfLayouts.firstWhere((l) => l.$1 == code, orElse: () => kLedgerPdfLayouts.first).$2;

/// Chips to pick the layout of one ledger PDF, shown in the report's export sheet.
class LedgerLayoutChips extends StatelessWidget {
  const LedgerLayoutChips({required this.value, required this.companyDefault, required this.onChanged, super.key});

  /// Picked layout for this print, or null for the company default.
  final String? value;
  final String companyDefault;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      ChoiceChip(
        label: Text('Company default (${ledgerPdfLayoutName(companyDefault)})'),
        selected: value == null,
        onSelected: (_) => onChanged(null),
      ),
      for (final l in kLedgerPdfLayouts)
        ChoiceChip(label: Text(l.$2), selected: value == l.$1, onSelected: (_) => onChanged(l.$1)),
    ],
  );
}
