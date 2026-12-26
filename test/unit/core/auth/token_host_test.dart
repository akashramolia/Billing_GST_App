import 'package:aristo_billing/core/auth/token_store.dart';
import 'package:aristo_billing/core/config/env.dart';
import 'package:flutter_test/flutter_test.dart';

/// Security review, Dec 2026: the login token is sent only to the API's own https host.
void main() {
  final apiHost = Uri.parse(Env.apiBaseUrl).host;

  test('sends the token to the API host over https', () {
    expect(sendsTokenTo('https://$apiHost/billing/api/v1/companies/1/logo'), isTrue);
  });

  test('never sends the token to another host or over http', () {
    expect(sendsTokenTo('https://evil.example/logo.png'), isFalse);
    expect(sendsTokenTo('http://$apiHost/billing/api/v1/companies/1/logo'), isFalse);
    expect(sendsTokenTo('https://$apiHost.evil.example/logo.png'), isFalse);
    expect(sendsTokenTo('not a url'), isFalse);
  });
}
