import 'package:aristo_billing/features/vouchers/presentation/line_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('picking a product fills its description (Akash 21 Dec)', () {
    expect(descriptionAfterPick('', null, 'Zinc plated, pack of 100'), 'Zinc plated, pack of 100');
    expect(descriptionAfterPick('', null, null), '');
  });

  test('switching product replaces the old product description but keeps typed text', () {
    expect(descriptionAfterPick('Old desc', 'Old desc', 'New desc'), 'New desc');
    expect(descriptionAfterPick('Cut to 2 m', 'Old desc', 'New desc'), 'Cut to 2 m');
  });
}
