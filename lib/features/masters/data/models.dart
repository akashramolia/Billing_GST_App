import 'package:decimal/decimal.dart';

import '../../../core/network/json.dart';

enum GroupNature {
  assets('asset', 'Assets'),
  liabilities('liability', 'Liabilities'),
  income('income', 'Income'),
  expenses('expense', 'Expenses');

  const GroupNature(this.key, this.label);

  /// Value in the API.
  final String key;
  final String label;

  static GroupNature parse(String? v) =>
      GroupNature.values.firstWhere((n) => n.key == v?.toLowerCase(), orElse: () => GroupNature.assets);
}

class AccountGroup {
  const AccountGroup({
    required this.id,
    required this.name,
    this.parentId,
    this.parentName,
    this.nature = GroupNature.assets,
    this.affectsGrossProfit = false,
    this.notes,
    this.isSystem = false,
    this.canDelete = true,
    this.children = const [],
    this.ledgerCount = 0,
  });

  final int id;
  final String name;
  final int? parentId;
  final String? parentName;
  final GroupNature nature;
  final bool affectsGrossProfit;
  final String? notes;
  final bool isSystem;
  final bool canDelete;
  final List<AccountGroup> children;
  final int ledgerCount;

  bool get isPrimary => parentId == null;

  factory AccountGroup.fromJson(Map<String, dynamic> j) => AccountGroup(
    id: j.intOf('id'),
    name: j.str('name'),
    parentId: j.intOrNull('parent_id'),
    parentName: j.mapOrNull('parent')?.strOrNull('name') ?? j.strOrNull('parent_name'),
    nature: GroupNature.parse(j.strOrNull('nature')),
    affectsGrossProfit: j.boolOf('affects_gross_profit'),
    notes: j.strOrNull('notes'),
    isSystem: j.boolOf('is_system'),
    canDelete: j.boolOf('can_delete', !j.boolOf('is_system')),
    children: j.listOfMaps('children').map(AccountGroup.fromJson).toList(),
    ledgerCount: j.intOf('ledgers_count'),
  );

  /// Flattens a tree into (group, depth) pairs.
  static List<(AccountGroup, int)> flatten(List<AccountGroup> roots, [int depth = 0]) => [
    for (final g in roots) ...[(g, depth), ...flatten(g.children, depth + 1)],
  ];

  /// Builds a tree from a flat list using parentId.
  static List<AccountGroup> buildTree(List<AccountGroup> flat) {
    if (flat.any((g) => g.children.isNotEmpty)) return flat.where((g) => g.parentId == null).toList();
    final byParent = <int?, List<AccountGroup>>{};
    for (final g in flat) {
      byParent.putIfAbsent(g.parentId, () => []).add(g);
    }
    AccountGroup attach(AccountGroup g) => g._withChildren((byParent[g.id] ?? []).map(attach).toList());
    return (byParent[null] ?? []).map(attach).toList();
  }

  AccountGroup _withChildren(List<AccountGroup> c) => AccountGroup(
    id: id,
    name: name,
    parentId: parentId,
    parentName: parentName,
    nature: nature,
    affectsGrossProfit: affectsGrossProfit,
    notes: notes,
    isSystem: isSystem,
    canDelete: canDelete,
    children: c,
    ledgerCount: ledgerCount,
  );
}

/// Balance with Dr/Cr side.
class DrCr {
  const DrCr(this.amount, this.isDebit);
  final Decimal amount;
  final bool isDebit;

  String get side => isDebit ? 'Dr' : 'Cr';

  static DrCr fromJson(Map<String, dynamic> j, String amountKey, String typeKey, {bool defaultDebit = true}) {
    final amt = j.dec(amountKey);
    final type = j.strOrNull(typeKey)?.toLowerCase();
    if (type == null) {
      // Signed amount: positive = Dr.
      return DrCr(amt.abs(), amt >= Decimal.zero ? defaultDebit : !defaultDebit);
    }
    return DrCr(amt.abs(), type == 'dr' || type == 'debit');
  }
}

class Ledger {
  const Ledger({
    required this.id,
    required this.name,
    this.code,
    this.groupId,
    this.groupName,
    this.opening,
    this.balance,
    this.gstApplicable = false,
    this.gstin,
    this.pan,
    this.address,
    this.city,
    this.stateId,
    this.stateName,
    this.stateCode,
    this.pincode,
    this.mobile,
    this.email,
    this.creditLimit,
    this.creditDays,
    this.bankName,
    this.accountNo,
    this.ifsc,
    this.billByBill = false,
    this.isActive = true,
    this.isSystem = false,
    this.canDelete = true,
    this.partyType,
    this.groupNature,
  });

  final int id;
  final String name;
  final String? code;
  final int? groupId;
  final String? groupName;
  final DrCr? opening;
  final DrCr? balance;
  final bool gstApplicable;
  final String? gstin;
  final String? pan;
  final String? address;
  final String? city;
  final int? stateId;
  final String? stateName;
  final String? stateCode;
  final String? pincode;
  final String? mobile;
  final String? email;
  final Decimal? creditLimit;
  final int? creditDays;
  final String? bankName;
  final String? accountNo;
  final String? ifsc;
  final bool billByBill;
  final bool isActive;
  final bool isSystem;
  final bool canDelete;

  /// `customer`, `supplier` or null.
  final String? partyType;
  final String? groupNature;

  factory Ledger.fromJson(Map<String, dynamic> j) {
    final group = j.mapOrNull('group');
    final state = j.mapOrNull('state');
    final bal = j.containsKey('balance') || j.containsKey('closing_balance')
        ? DrCr.fromJson(
            j,
            j.containsKey('balance') ? 'balance' : 'closing_balance',
            j.containsKey('balance_type') ? 'balance_type' : 'closing_balance_type',
          )
        : null;
    return Ledger(
      id: j.intOf('id'),
      name: j.str('name'),
      code: j.strOrNull('code'),
      groupId: j.intOrNull('group_id') ?? group?.intOrNull('id'),
      groupName: group?.strOrNull('name') ?? j.strOrNull('group_name'),
      groupNature: group?.strOrNull('nature'),
      opening: DrCr.fromJson(
        j,
        'opening_balance',
        j.containsKey('opening_type') ? 'opening_type' : 'opening_balance_type',
      ),
      balance: bal,
      gstApplicable: j.boolOf('gst_applicable'),
      gstin: j.strOrNull('gstin'),
      pan: j.strOrNull('pan'),
      address: j.strOrNull('address'),
      city: j.strOrNull('city'),
      stateId: j.intOrNull('state_id') ?? state?.intOrNull('id'),
      stateName: state?.strOrNull('name') ?? j.strOrNull('state_name'),
      stateCode: (j.strOrNull('state_code') ?? state?.strOrNull('code'))?.padLeft(2, '0'),
      pincode: j.strOrNull('pincode'),
      mobile: j.strOrNull('mobile'),
      email: j.strOrNull('email'),
      creditLimit: j.decOrNull('credit_limit'),
      creditDays: j.intOrNull('credit_days'),
      bankName: j.strOrNull('bank_name'),
      accountNo: j.strOrNull('bank_account_no') ?? j.strOrNull('account_no'),
      ifsc: j.strOrNull('ifsc'),
      billByBill: j.boolOf('maintain_bill_by_bill', j.boolOf('bill_by_bill')),
      isActive: j.boolOf('is_active', true),
      isSystem: j.boolOf('is_system'),
      canDelete: j.boolOf('can_delete', !j.boolOf('is_system')),
      partyType: j.strOrNull('party_type'),
    );
  }
}

class Category {
  const Category({required this.id, required this.name, this.productCount = 0});
  final int id;
  final String name;
  final int productCount;
  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: j.intOf('id'), name: j.str('name'), productCount: j.intOf('products_count'));
}

class Salesman {
  const Salesman({required this.id, required this.name, this.mobile, this.isActive = true});
  final int id;
  final String name;
  final String? mobile;
  final bool isActive;
  factory Salesman.fromJson(Map<String, dynamic> j) => Salesman(
    id: j.intOf('id'),
    name: j.str('name'),
    mobile: j.strOrNull('mobile'),
    isActive: j.boolOf('is_active', true),
  );
}

/// One GST rate of the company (Masters → GST tax masters).
class GstTaxRate {
  const GstTaxRate({required this.id, required this.rate, this.name, this.isActive = true});
  final int id;
  final Decimal rate;
  final String? name;
  final bool isActive;
  factory GstTaxRate.fromJson(Map<String, dynamic> j) => GstTaxRate(
    id: j.intOf('id'),
    rate: j.dec('rate'),
    name: j.strOrNull('name'),
    isActive: j.boolOf('is_active', true),
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    this.code,
    this.description,
    this.barcode,
    this.categoryId,
    this.categoryName,
    this.isService = false,
    this.unitId,
    this.unitCode,
    this.hsn,
    required this.gstRate,
    this.purchaseRate,
    this.salesRate,
    this.ratesIncludeTax = false,
    this.openingQty,
    this.openingRate,
    this.minStock,
    this.currentStock,
    this.stockValue,
    this.isActive = true,
    this.canDelete = true,
  });

  final int id;
  final String name;
  final String? code;
  final String? description;
  final String? barcode;
  final int? categoryId;
  final String? categoryName;
  final bool isService;
  final int? unitId;
  final String? unitCode;
  final String? hsn;
  final Decimal gstRate;
  final Decimal? purchaseRate;
  final Decimal? salesRate;
  final bool ratesIncludeTax;
  final Decimal? openingQty;
  final Decimal? openingRate;
  final Decimal? minStock;
  final Decimal? currentStock;
  final Decimal? stockValue;
  final bool isActive;
  final bool canDelete;

  bool get isLowStock =>
      !isService && minStock != null && currentStock != null && minStock! > Decimal.zero && currentStock! <= minStock!;

  factory Product.fromJson(Map<String, dynamic> j) {
    final cat = j.mapOrNull('category');
    final unit = j.mapOrNull('unit');
    return Product(
      id: j.intOf('id'),
      name: j.str('name'),
      code: j.strOrNull('code'),
      description: j.strOrNull('description'),
      barcode: j.strOrNull('barcode'),
      categoryId: j.intOrNull('category_id') ?? cat?.intOrNull('id'),
      categoryName: cat?.strOrNull('name') ?? j.strOrNull('category_name'),
      isService: j.str('type').toLowerCase() == 'service',
      unitId: j.intOrNull('unit_id') ?? unit?.intOrNull('id'),
      unitCode: unit?.strOrNull('code') ?? j.strOrNull('unit_code') ?? j.strOrNull('unit'),
      hsn: j.strOrNull('hsn_sac') ?? j.strOrNull('hsn_code') ?? j.strOrNull('hsn'),
      gstRate: j.dec('gst_rate'),
      purchaseRate: j.decOrNull('purchase_rate'),
      salesRate: j.decOrNull('sales_rate'),
      ratesIncludeTax: j.boolOf('rate_includes_tax', j.boolOf('rates_include_tax')),
      openingQty: j.decOrNull('opening_qty'),
      openingRate: j.decOrNull('opening_rate'),
      minStock: j.decOrNull('min_stock_alert') ?? j.decOrNull('min_stock'),
      currentStock: j.decOrNull('current_stock') ?? j.decOrNull('stock'),
      stockValue: j.decOrNull('stock_value'),
      isActive: j.boolOf('is_active', true),
      canDelete: j.boolOf('can_delete', true),
    );
  }
}
