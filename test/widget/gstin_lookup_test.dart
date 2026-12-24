import 'dart:convert';
import 'dart:typed_data';

import 'package:aristo_billing/core/network/api_client.dart';
import 'package:aristo_billing/features/masters/presentation/ledger_form_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Answers the lookup endpoints; the business is made up.
class _FakeServer implements HttpClientAdapter {
  _FakeServer({this.available = true, this.error});
  final bool available;
  final String? error;
  int lookups = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    var status = 200;
    Object answer = {'data': <Object>[]};
    if (options.path.endsWith('/states')) {
      answer = {
        'data': [
          {'id': 7, 'name': 'Gujarat', 'gst_code': '24'},
        ],
      };
    } else if (options.path.endsWith('/tools/fetch-gstin')) {
      if (options.method == 'GET') {
        answer = {
          'data': {'available': available},
        };
      } else {
        lookups++;
        if (error != null) {
          status = 422;
          answer = {
            'message': error,
            'code': 'GSTIN_NOT_FOUND',
            'errors': {
              'gstin': [error],
            },
          };
        } else {
          answer = {
            'data': {
              'gstin': options.data['gstin'],
              'name': 'SHREE TEST TRADERS',
              'legal_name': 'RAMESH TEST PATEL',
              'status': 'Active',
              'is_active': true,
              'address': '12, RING ROAD',
              'city': 'Surat',
              'pincode': '395001',
              'state_id': 7,
              'pan': 'AAPFU0939F',
            },
          };
        }
      }
    }
    return ResponseBody.fromString(
      jsonEncode(answer),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  const gstin = '27AAPFU0939F1ZV'; // Well-known sample GSTIN with a correct check digit.

  Future<void> open(WidgetTester tester, _FakeServer server) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))..httpClientAdapter = server;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(ApiClient(dio))],
        child: const MaterialApp(home: LedgerFormScreen(mode: LedgerMode.client)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  String textOf(WidgetTester tester, String label) => tester.widget<TextFormField>(field(label)).controller!.text;

  testWidgets('Fetch fills the client form from the GSTIN', (tester) async {
    await open(tester, _FakeServer());
    await tester.enterText(field('GSTIN'), gstin);
    await tester.tap(find.text('Fetch'));
    await tester.pumpAndSettle();

    expect(textOf(tester, 'Firm name *'), 'SHREE TEST TRADERS');
    expect(textOf(tester, 'Address'), '12, RING ROAD');
    expect(textOf(tester, 'City'), 'Surat');
    expect(textOf(tester, 'Pincode'), '395001');
    expect(find.text('Gujarat (24)'), findsOneWidget);
    expect(find.textContaining('RAMESH TEST PATEL'), findsOneWidget);
  });

  testWidgets('a firm name already typed is kept', (tester) async {
    await open(tester, _FakeServer());
    await tester.enterText(field('Firm name *'), 'My name');
    await tester.enterText(field('GSTIN'), gstin);
    await tester.tap(find.text('Fetch'));
    await tester.pumpAndSettle();

    expect(textOf(tester, 'Firm name *'), 'My name');
    expect(textOf(tester, 'City'), 'Surat');
  });

  testWidgets('a mistyped GSTIN is not sent, and a server message is shown', (tester) async {
    final server = _FakeServer(error: 'No business was found for this GSTIN.');
    await open(tester, server);
    await tester.enterText(field('GSTIN'), '27AAPFU0939F1ZA');
    await tester.tap(find.text('Fetch'));
    await tester.pumpAndSettle();
    expect(server.lookups, 0);

    await tester.enterText(field('GSTIN'), gstin);
    await tester.tap(find.text('Fetch'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(server.lookups, 1);
    expect(textOf(tester, 'Firm name *'), '');
  });

  testWidgets('the button is hidden until the lookup is set up', (tester) async {
    await open(tester, _FakeServer(available: false));
    expect(find.text('Fetch'), findsNothing);
  });
}
