import 'package:aristo_billing/app/routes_business.dart';
import 'package:aristo_billing/core/auth/access.dart';
import 'package:aristo_billing/features/auth/data/user.dart';
import 'package:aristo_billing/features/home/menus.dart';
import 'package:aristo_billing/features/reports/data/report_catalog.dart';
import 'package:aristo_billing/features/vouchers/data/voucher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// APP-USR-01: what a role opens in the app.
void main() {
  final operator = AppUser.fromJson({
    'id': 2,
    'name': 'Meena',
    'email': 'meena@example.com',
    'is_owner': false,
    'role': {'id': 5, 'name': 'Billing operator'},
    'permissions': {
      'sales': ['view', 'create', 'edit'],
      'receipts': ['view', 'create'],
      'clients': ['view', 'create', 'edit'],
      'products': ['view'],
    },
  });

  test('the owner and a server without roles allow everything', () {
    final owner = AppUser.fromJson({'id': 1, 'is_owner': true, 'permissions': <String, dynamic>{}});
    final old = AppUser.fromJson({'id': 1});
    for (final a in [owner.access, old.access]) {
      expect(a.can('sales.delete'), isTrue);
      expect(a.canOpen('/settings/users'), isTrue);
    }
  });

  test('a user without a role gets nothing', () {
    // PHP sends an empty map as a list.
    final a = AppUser.fromJson({'id': 1, 'is_owner': false, 'permissions': <dynamic>[]}).access;
    expect(a.canOpen('/vouchers/sales'), isFalse);
    expect(a.canOpen('/dashboard'), isTrue);
  });

  test('a billing operator opens only their screens', () {
    final a = operator.access;
    expect(operator.roleName, 'Billing operator');
    for (final r in [
      '/vouchers/sales',
      '/vouchers/sales/new?party_id=4',
      '/vouchers/proforma/12/edit',
      '/vouchers/receipt/new',
      '/clients/new',
      '/clients/3/edit',
      '/products/7',
      '/companies',
      '/settings/profile',
    ]) {
      expect(a.canOpen(r), isTrue, reason: r);
    }
    for (final r in [
      '/vouchers/purchase',
      '/vouchers/receipt/9/edit',
      '/vouchers/credit_note?note=item',
      '/purchases/from-pdf',
      '/products/new',
      '/ledgers',
      '/groups',
      '/salesmen',
      '/reports/profit-loss',
      '/reports/sales-register',
      '/eway-bills/generate',
      '/companies/new',
      '/companies/1/edit',
      '/bank-book/import',
      '/settings/users',
      '/settings/roles',
      '/settings/backup',
      '/settings/import',
      '/settings/month-lock',
    ]) {
      expect(a.canOpen(r), isFalse, reason: r);
    }
    expect(a.can('sales.delete'), isFalse);
    expect(a.can('sales.delete|sales.edit'), isTrue);
  });

  test('every report and menu item has a permission', () {
    for (final r in kReports) {
      expect(reportNeeds(r.key), isNot(Access.owner), reason: r.key);
    }
    for (final s in [...mastersMenu, ...vouchersMenu]) {
      for (final i in s.items) {
        expect(routeNeeds(i.route), isNot(Access.owner), reason: i.route);
      }
    }
  });

  test('only these screens are for the owner', () {
    final owner = <String>[];
    for (final r in businessRoutes.whereType<GoRoute>()) {
      final path = r.path
          .replaceFirst(':type', VoucherType.sales.key)
          .replaceFirst(':key', 'day-book')
          .replaceFirst(':mode', 'print')
          .replaceAll(':id', '1');
      if (routeNeeds(path) == Access.owner) owner.add(r.path);
    }
    expect(owner, ['/bank-book/import', '/settings/users', '/settings/roles']);
  });
}
