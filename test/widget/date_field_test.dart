import 'package:aristo_billing/core/widgets/fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<DateTime?>> pump(
    WidgetTester tester, {
    DateTime? value,
    DateTime? first,
    DateTime? last,
    bool required = false,
    GlobalKey<FormState>? formKey,
  }) async {
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: Column(
              children: [
                DateField(
                  label: 'Invoice date',
                  value: value,
                  firstDate: first,
                  lastDate: last,
                  required: required,
                  onChanged: changes.add,
                ),
                const TextField(key: Key('other')),
              ],
            ),
          ),
        ),
      ),
    );
    return changes;
  }

  testWidgets('shows the date and takes a typed one', (tester) async {
    final changes = await pump(tester, value: DateTime(2026, 12, 22));
    expect(find.text('22-12-2026'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '05-01-2026');
    expect(changes.last, DateTime(2026, 1, 5));
  });

  testWidgets('writes a short form out in full when leaving the box', (tester) async {
    final changes = await pump(tester);
    await tester.tap(find.byType(TextFormField));
    await tester.enterText(find.byType(TextFormField), '5/1/26');
    await tester.tap(find.byKey(const Key('other')));
    await tester.pump();
    expect(changes.last, DateTime(2026, 1, 5));
    expect(find.text('05-01-2026'), findsOneWidget);
  });

  testWidgets('a date that does not exist is refused with a message', (tester) async {
    final formKey = GlobalKey<FormState>();
    final changes = await pump(tester, value: DateTime(2026, 12, 22), formKey: formKey);
    await tester.enterText(find.byType(TextFormField), '31-02-2026');
    expect(changes, isEmpty);
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text(DateField.invalidMessage), findsOneWidget);
  });

  testWidgets('a date outside the financial year is refused', (tester) async {
    final formKey = GlobalKey<FormState>();
    final changes = await pump(tester, first: DateTime(2026, 4, 1), last: DateTime(2027, 3, 31), formKey: formKey);
    await tester.enterText(find.byType(TextFormField), '01-04-2027');
    expect(changes, isEmpty);
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Pick a date from 01-04-2026 to 31-03-2027'), findsOneWidget);
  });

  testWidgets('an empty box is not refused by the field itself', (tester) async {
    final formKey = GlobalKey<FormState>();
    await pump(tester, required: true, formKey: formKey);
    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('the calendar button still picks a date', (tester) async {
    final changes = await pump(tester, value: DateTime(2026, 12, 22));
    await tester.tap(find.byTooltip('Pick from calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(changes.last, DateTime(2026, 12, 15));
    expect(find.text('15-12-2026'), findsOneWidget);
  });
}
