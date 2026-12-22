import 'package:aristo_billing/core/widgets/search_picker.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every sales bill needs a client (Akash 22 Dec): the Client field is required and says why.
void main() {
  Future<GlobalKey<FormState>> pumpField(WidgetTester tester, {String? requiredMessage}) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: PickerField<String>(
              label: 'Client',
              required: true,
              requiredMessage: requiredMessage,
              value: null,
              display: (s) => s,
              pick: (_) async => null,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    return form;
  }

  testWidgets('a sales bill without a client is not saved and shows a clear message', (tester) async {
    final form = await pumpField(tester, requiredMessage: customerRequiredMessage);
    expect(find.text('Client *'), findsOneWidget);
    expect(find.byTooltip('Clear'), findsNothing);

    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Choose a client for this sales bill.'), findsOneWidget);
  });

  testWidgets('other required pickers keep the generic message', (tester) async {
    final form = await pumpField(tester);
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Client is required'), findsOneWidget);
  });
}
