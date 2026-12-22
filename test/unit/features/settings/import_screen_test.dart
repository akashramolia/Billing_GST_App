import 'package:aristo_billing/features/settings/presentation/import_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('commit result line counts new, updated and skipped rows', () {
    expect(importResultLine({'created': 41, 'updated': 0, 'skipped': 0}), 'Imported: 41 new, 0 updated, 0 skipped');
    expect(importResultLine({}), 'Imported: 0 new, 0 updated, 0 skipped');
  });

  test('existing-name line says how many exist and how many are new (Akash 22 Dec)', () {
    expect(
      existingChoiceLine(6, 2),
      '6 of these names are already in your list and 2 are new. Choose what to do with the existing ones:',
    );
    expect(
      existingChoiceLine(1, 0),
      '1 of these names is already in your list. Choose what to do with the existing one:',
    );
  });
}
