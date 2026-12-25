import 'package:aristo_billing/features/admin/data/admin_repository.dart';
import 'package:aristo_billing/core/network/paged.dart';
import 'package:aristo_billing/core/update/update_gate.dart';
import 'package:aristo_billing/features/auth/data/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppUser reads platform admin and impersonator flags', () {
    final admin = AppUser.fromJson({'id': 1, 'name': 'Akash', 'email': 'a@x.in', 'is_platform_admin': true});
    expect(admin.isPlatformAdmin, isTrue);
    expect(admin.isImpersonated, isFalse);

    final viewed = AppUser.fromJson({
      'id': 9,
      'name': 'Owner',
      'email': 'o@x.in',
      'is_platform_admin': false,
      'impersonator': {'id': 1, 'name': 'Akash'},
    });
    expect(viewed.isImpersonated, isTrue);
    expect(viewed.impersonatorName, 'Akash');

    final plain = AppUser.fromJson({'id': 2, 'name': 'B', 'email': 'b@x.in', 'impersonator': null});
    expect(plain.isPlatformAdmin, isFalse);
    expect(plain.isImpersonated, isFalse);
  });

  test('Subscriber parses list and detail fields', () {
    final s = const Subscriber({
      'id': 5,
      'name': 'Shree Traders',
      'email': 's@x.in',
      'mobile': '9876543210',
      'status': 'suspended',
      'companies_count': 2,
      'users_count': 1,
      'created_at': '2026-12-15T10:00:00Z',
      'deletion_requested_at': null,
      'users': [
        {'id': 7, 'name': 'Owner', 'email': 's@x.in'},
      ],
      'companies': [
        {'id': 3, 'name': 'Shree', 'gstin': '24AAAAA0000A1Z5'},
      ],
      'vouchers_count': 42,
    });
    expect(s.id, 5);
    expect(s.isSuspended, isTrue);
    expect(s.companiesCount, 2);
    expect(s.createdAt, isNotNull);
    expect(s.deletionRequestedAt, isNull);
    expect(s.users, hasLength(1));
    expect(s.companies.first['gstin'], '24AAAAA0000A1Z5');
    expect(s.vouchersCount, 42);
  });

  test('UpdateRequired falls back to the Play Store link', () {
    final u = UpdateRequired.fromJson({'latest_version': '0.2.0', 'store_url': null, 'message': 'Please update'});
    expect(u.latestVersion, '0.2.0');
    expect(u.url, UpdateRequired.defaultStoreUrl);
    // Only a Play Store or App Store https link is opened (security review, Dec 2026).
    expect(const UpdateRequired(storeUrl: 'https://x.in/app').url, UpdateRequired.defaultStoreUrl);
    expect(const UpdateRequired(storeUrl: 'http://play.google.com/store/apps/details?id=x').url, UpdateRequired.defaultStoreUrl);
    expect(
      const UpdateRequired(storeUrl: 'https://play.google.com/store/apps/details?id=billing.aristo.org.beta').url,
      'https://play.google.com/store/apps/details?id=billing.aristo.org.beta',
    );
  });

  test('AppVersionRow parses admin list rows', () {
    const v = AppVersionRow({'id': 3, 'platform': 'android', 'version': '0.1.0', 'update_required': true});
    expect(v.updateRequired, isTrue);
    expect(v.version, '0.1.0');
  });

  test('Admin roles: super vs group', () {
    final g = AppUser.fromJson({
      'id': 4,
      'name': 'G',
      'email': 'g@x.in',
      'is_platform_admin': true,
      'admin_role': 'group',
    });
    expect(g.isGroupAdmin, isTrue);
    expect(g.isSuperAdmin, isFalse);
    final s = AppUser.fromJson({
      'id': 1,
      'name': 'A',
      'email': 'a@x.in',
      'is_platform_admin': true,
      'admin_role': 'super',
    });
    expect(s.isSuperAdmin, isTrue);
    final u = AppUser.fromJson({'id': 9, 'name': 'U', 'email': 'u@x.in'});
    expect(u.isSuperAdmin || u.isGroupAdmin, isFalse);
  });

  test('Paged reads meta.totals', () {
    final p = Paged.fromJson({
      'data': [<String, dynamic>{}],
      'meta': {
        'current_page': 1,
        'last_page': 3,
        'total': 60,
        'totals': {'amount': '1500.50'},
      },
    }, (m) => m);
    expect(p.totals['amount'], '1500.50');
    expect(p.hasMore, isTrue);
  });
}
