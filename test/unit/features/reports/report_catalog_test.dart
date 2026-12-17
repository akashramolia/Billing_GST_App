import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every group_by value is one the server accepts (APP-RPT-06)', () {
    const allowed = {'none', 'day', 'month', 'year', 'party'};
    for (final r in kReports) {
      for (final g in r.groupBy) {
        expect(allowed, contains(g.$1), reason: '${r.key} sends group_by=${g.$1}');
      }
    }
    expect(kReports.firstWhere((r) => r.key == 'sales-register').groupBy.first, ('none', 'Date-wise'));
  });
}
