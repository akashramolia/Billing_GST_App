import 'package:aristo_billing/core/money/money.dart';
import 'package:aristo_billing/core/validators/validators.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('money', () {
    test('Indian grouping', () {
      expect(formatInr(Decimal.parse('1234567.8')), '₹ 12,34,567.80');
      expect(formatInr(Decimal.parse('999')), '₹ 999.00');
      expect(formatInr(Decimal.parse('100000')), '₹ 1,00,000.00');
      expect(formatInr(Decimal.parse('-1500.5')), '-₹ 1,500.50');
      expect(formatInr(Decimal.parse('123456789012.34'), symbol: false), '1,23,45,67,89,012.34');
    });
    test('half-up rounding', () {
      expect(toApi(Decimal.parse('2.345')), '2.35');
      expect(toApi(Decimal.parse('2.344')), '2.34');
      expect(toApi(Decimal.parse('0.125'), 2), '0.13');
    });
    test('quantity format strips zeros', () {
      expect(formatQty(Decimal.parse('1.250')), '1.25');
      expect(formatQty(Decimal.parse('10.000')), '10');
    });
    test('dec parses loosely', () {
      expect(dec('1,234.50'), Decimal.parse('1234.50'));
      expect(dec(null), Decimal.zero);
      expect(dec('abc'), Decimal.zero);
    });
  });

  group('validators', () {
    test('GSTIN checksum', () {
      expect(Validators.isValidGstin('27AAPFU0939F1ZV'), isTrue);
      expect(Validators.isValidGstin('27AAPFU0939F1ZA'), isFalse);
      expect(Validators.isValidGstin('27AAPFU0939F1Z'), isFalse);
      final first14 = '24ABCDE1234F1Z';
      expect(Validators.isValidGstin(first14 + Validators.gstinCheckChar(first14)), isTrue);
    });
    test('GSTIN state code match', () {
      expect(Validators.gstin('27AAPFU0939F1ZV', stateCode: '27'), isNull);
      expect(Validators.gstin('27AAPFU0939F1ZV', stateCode: '24'), isNotNull);
      expect(Validators.gstin(''), isNull);
      expect(Validators.panFromGstin('27AAPFU0939F1ZV'), 'AAPFU0939F');
    });
    test('PAN, mobile, pincode, IFSC, HSN, email', () {
      expect(Validators.pan('ABCDE1234F'), isNull);
      expect(Validators.pan('ABCD1234F'), isNotNull);
      expect(Validators.mobile('9876543210'), isNull);
      expect(Validators.mobile('5876543210'), isNotNull);
      expect(Validators.pincode('380001'), isNull);
      expect(Validators.pincode('080001'), isNotNull);
      expect(Validators.ifsc('SBIN0001234'), isNull);
      expect(Validators.ifsc('SBIN1001234'), isNotNull);
      expect(Validators.hsn('8471'), isNull);
      expect(Validators.hsn('84713'), isNotNull);
      expect(Validators.email('a@b.co'), isNull);
      expect(Validators.email('a@b'), isNotNull);
      expect(Validators.email('', isRequired: true), isNotNull);
    });
    test('password and amount', () {
      expect(Validators.password('abc12345'), isNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.amount('-1'), isNotNull);
      expect(Validators.amount('0', positive: true), isNotNull);
      expect(Validators.amount('12.5'), isNull);
    });
  });
}
