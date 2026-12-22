import 'package:aristo_billing/core/validators/date_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 22);

  group('parseTypedDate', () {
    const good = {
      '05-01-2026': (2026, 1, 5),
      '05/01/2026': (2026, 1, 5),
      '05.01.2026': (2026, 1, 5),
      '5 1 2026': (2026, 1, 5),
      '5-1-2026': (2026, 1, 5),
      '05-01-26': (2026, 1, 5),
      '05012026': (2026, 1, 5),
      '050126': (2026, 1, 5),
      '31-3': (2026, 3, 31),
      '  22-12-2026 ': (2026, 12, 22),
      '29-02-2028': (2028, 2, 29),
    };
    good.forEach((typed, want) {
      test('reads "$typed"', () {
        expect(parseTypedDate(typed, today: today), DateTime(want.$1, want.$2, want.$3));
      });
    });

    for (final typed in [
      '',
      '29-02-2026',
      '31-04-2026',
      '05-13-2026',
      '00-01-2026',
      '12/31/2026',
      '05-01-202',
      'today',
      '01-01-2300',
    ]) {
      test('refuses "$typed"', () => expect(parseTypedDate(typed, today: today), isNull));
    }
  });

  group('DateTextFormatter', () {
    TextEditingValue type(String before, String after) =>
        DateTextFormatter().formatEditUpdate(TextEditingValue(text: before), TextEditingValue(text: after));

    test('adds the dashes while typing digits', () {
      expect(type('0', '05').text, '05-');
      expect(type('05-0', '05-01').text, '05-01-');
      expect(type('05-01-202', '05-01-2026').text, '05-01-2026');
    });

    test('does not add a dash while deleting', () => expect(type('05-', '05').text, '05'));

    test('drops letters and stops at 10 characters', () {
      expect(type('', '5a/1b').text, '5/1');
      expect(type('05-01-2026', '05-01-20261').text, '05-01-2026');
    });
  });
}
