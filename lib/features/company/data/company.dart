import '../../../core/auth/access.dart';
import '../../../core/network/json.dart';

class Company {
  const Company({
    required this.id,
    required this.name,
    this.address,
    this.city,
    this.stateId,
    this.stateName,
    this.stateCode,
    this.gstin,
    this.pan,
    this.mobile,
    this.email,
    this.pincode,
    this.logoUrl,
    this.canDelete = true,
    this.businessName,
    this.access,
  });

  final int id;
  final String name;
  final String? address;
  final String? city;
  final int? stateId;
  final String? stateName;
  final String? stateCode;
  final String? gstin;
  final String? pan;
  final String? mobile;
  final String? email;
  final String? pincode;
  final String? logoUrl;
  final bool canDelete;

  /// The subscriber the company belongs to; a user can work for several (APP-USR-05).
  final String? businessName;

  /// What the user may do in this company. Only the list of companies sends it.
  final Access? access;

  factory Company.fromJson(Map<String, dynamic> j) {
    final state = j.mapOrNull('state');
    return Company(
      id: j.intOf('id'),
      name: j.str('name'),
      address: j.strOrNull('address'),
      city: j.strOrNull('city'),
      stateId: j.intOrNull('state_id') ?? state?.intOrNull('id'),
      stateName: state?.strOrNull('name') ?? j.strOrNull('state_name'),
      stateCode: (j.strOrNull('state_code') ?? state?.strOrNull('code'))?.padLeft(2, '0'),
      gstin: j.strOrNull('gstin'),
      pan: j.strOrNull('pan'),
      mobile: j.strOrNull('mobile'),
      email: j.strOrNull('email'),
      pincode: j.strOrNull('pincode'),
      logoUrl: j.strOrNull('logo_url'),
      canDelete: j.boolOf('can_delete', true),
      businessName: j.strOrNull('business_name'),
      access: switch (j.mapOrNull('access')) {
        null => null,
        final a => Access.fromJson(a),
      },
    );
  }
}

class FinancialYear {
  const FinancialYear({
    required this.id,
    required this.label,
    required this.startDate,
    required this.endDate,
    this.isLocked = false,
    this.isCurrent = false,
  });

  final int id;

  /// e.g. "2026-27"
  final String label;
  final DateTime startDate;
  final DateTime endDate;
  final bool isLocked;
  final bool isCurrent;

  bool contains(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return !day.isBefore(startDate) && !day.isAfter(endDate);
  }

  factory FinancialYear.fromJson(Map<String, dynamic> j) {
    final start = j.dateOrNull('start_date') ?? DateTime(DateTime.now().year, 4, 1);
    final end = j.dateOrNull('end_date') ?? DateTime(start.year + 1, 3, 31);
    return FinancialYear(
      id: j.intOf('id'),
      label: j.str('label', j.str('name', fyLabel(start))),
      startDate: start,
      endDate: end,
      isLocked: j.boolOf('is_locked'),
      isCurrent: j.boolOf('is_current'),
    );
  }

  static String fyLabel(DateTime start) => '${start.year}-${((start.year + 1) % 100).toString().padLeft(2, '0')}';

  /// FY (April–March) start date that contains [d].
  static DateTime fyStartFor(DateTime d) => DateTime(d.month >= 4 ? d.year : d.year - 1, 4, 1);
}
