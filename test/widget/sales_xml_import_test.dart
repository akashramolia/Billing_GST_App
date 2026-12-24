import 'package:aristo_billing/features/vouchers/presentation/sales_xml_import_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> checked({String status = 'validated', int valid = 2}) => {
  'id': 7,
  'status': status,
  'total': 3,
  'valid': valid,
  'invalid': 1,
  'existing': 0,
  'new_clients': ['Kiran Tool Works'],
  'new_products': ['CNC JOB WORK', '25 MM COUPLER'],
  'preview': [
    {
      'row': 1,
      'ok': true,
      'existing': false,
      'number': 'AB/02',
      'date': '01-04-2026',
      'party': 'Kiran Tool Works',
      'party_status': 'new',
      'items': 2,
      'file_total': '16032.00',
      'total': '16032.00',
      'status': 'Ready',
      'notes': '',
    },
    {
      'row': 2,
      'ok': true,
      'existing': false,
      'number': 'AB/01',
      'date': '01-04-2026',
      'party': 'Nova Infra',
      'party_status': 'existing',
      'items': 1,
      'file_total': '6195.00',
      'total': '6196.00',
      'status': 'Ready',
      'notes': '',
    },
    {
      'row': 3,
      'ok': false,
      'existing': false,
      'number': 'AB/03',
      'date': '07-04-2026',
      'party': 'Nova Infra',
      'party_status': 'existing',
      'items': 1,
      'file_total': '85158.00',
      'total': '85158.00',
      'status': 'Has problems',
      'notes': 'Not enough stock of 25 MM COUPLER: the bill needs 1739, 0 in stock.',
    },
  ],
};

Future<void> show(WidgetTester tester, Map<String, dynamic> imp, {VoidCallback? onImport}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SalesXmlPreview(import: imp, onImport: onImport),
        ),
      ),
    ),
  );
}

void main() {
  test('result line matches the web', () {
    expect(
      salesImportResultLine({'created': 12, 'skipped': 1, 'already_in_books': 1}),
      'Imported 12 bills. 1 skipped (1 already in your books).',
    );
    expect(salesImportResultLine({'created': 1, 'skipped': 0}), 'Imported 1 bill.');
  });

  testWidgets('shows every bill, new clients and products, and imports the ready ones', (tester) async {
    var pressed = false;
    await show(tester, checked(), onImport: () => pressed = true);
    expect(find.text('AB/02 · Kiran Tool Works (new)'), findsOneWidget);
    expect(find.textContaining('Not enough stock of 25 MM COUPLER'), findsOneWidget);
    expect(find.textContaining('Total in file 6195.00, here 6196.00'), findsOneWidget);
    expect(find.textContaining('CNC JOB WORK, 25 MM COUPLER'), findsOneWidget);
    await tester.tap(find.text('Import 2 bills'));
    expect(pressed, isTrue);
  });

  testWidgets('says so when no bill can be imported', (tester) async {
    await show(tester, checked(valid: 0), onImport: () {});
    expect(find.textContaining('No bill in this file can be imported'), findsOneWidget);
    expect(find.textContaining('Import 0'), findsNothing);
  });

  testWidgets('shows the result after importing', (tester) async {
    await show(tester, {...checked(status: 'committed'), 'created': 2, 'skipped': 1});
    expect(find.text('Imported 2 bills. 1 skipped.'), findsOneWidget);
  });
}
