import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/access.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/folded_menu.dart';
import '../../core/widgets/ui.dart';
import '../company/presentation/company_screens.dart';

class MenuItemData {
  const MenuItemData(this.title, this.icon, this.route, {this.subtitle});
  final String title;
  final IconData icon;
  final String route;
  final String? subtitle;
}

class MenuSection {
  const MenuSection(this.title, this.items);
  final String title;
  final List<MenuItemData> items;
}

/// Menu used by the Masters and Vouchers tabs, in the Reports-menu style (APP-UI-01):
/// "● Section" headings and outlined tiles with a coloured icon, 2 per row on phones.
class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<MenuSection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final allowed = [
      for (final s in sections)
        MenuSection(s.title, [
          for (final i in s.items)
            if (access.canOpen(i.route)) i,
        ]),
    ].where((s) => s.items.isNotEmpty).toList();
    final folded = ref.watch(foldedMenuProvider).value ?? const <String>{};
    return Scaffold(
      appBar: CompanyAppBar(title: title),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (allowed.isEmpty) const SizedBox(height: 240, child: EmptyView(message: 'Your role has no screens here')),
          for (final (n, s) in allowed.indexed) ...[
            SectionTitle(
              s.title,
              color: Accents.at(context, n),
              count: s.items.length,
              open: !folded.contains('$title/${s.title}'),
              onToggle: () => ref.read(foldedMenuProvider.notifier).toggle('$title/${s.title}'),
            ),
            if (!folded.contains('$title/${s.title}'))
              TileGrid(
                height: 62,
                children: [
                  for (final i in s.items)
                    MenuTile(
                      title: i.title,
                      subtitle: i.subtitle,
                      icon: i.icon,
                      color: Accents.at(context, n),
                      onTap: () => context.push(i.route),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

const mastersMenu = [
  MenuSection('Masters', [
    MenuItemData('Clients', Icons.people, '/clients', subtitle: 'Sundry Debtors'),
    MenuItemData('Suppliers', Icons.local_shipping, '/suppliers', subtitle: 'Sundry Creditors'),
    MenuItemData('Ledgers', Icons.menu_book, '/ledgers'),
    MenuItemData('Accounting groups', Icons.account_tree, '/groups'),
    MenuItemData('Products', Icons.inventory_2, '/products'),
    MenuItemData('Product categories', Icons.category, '/categories'),
    MenuItemData('GST tax masters', Icons.percent, '/gst-rates'),
    MenuItemData('Salesmen', Icons.badge, '/salesmen'),
  ]),
  MenuSection('Business', [MenuItemData('Companies', Icons.business, '/companies')]),
];

const vouchersMenu = [
  MenuSection('Sales', [
    MenuItemData('Sales invoice', Icons.receipt_long, '/vouchers/sales'),
    MenuItemData('Delivery challan', Icons.local_shipping, '/vouchers/delivery_challan'),
    MenuItemData('Proforma invoice', Icons.request_quote, '/vouchers/proforma'),
  ]),
  MenuSection('Purchase', [
    MenuItemData('Purchase invoice', Icons.shopping_cart, '/vouchers/purchase'),
    MenuItemData('Purchase bill from PDF', Icons.picture_as_pdf, '/purchases/from-pdf'),
    MenuItemData('Purchase challan', Icons.move_to_inbox, '/vouchers/purchase_challan'),
  ]),
  MenuSection('Credit / debit note', [
    MenuItemData('Credit note with stock', Icons.assignment_return, '/vouchers/credit_note?note=item'),
    MenuItemData('Debit note with stock', Icons.assignment_returned, '/vouchers/debit_note?note=item'),
  ]),
  MenuSection('Stock', [MenuItemData('Stock voucher', Icons.inventory, '/vouchers/stock_journal')]),
  MenuSection('E-way bill', [
    MenuItemData('Generate e-way bill', Icons.add_road, '/eway-bills/generate'),
    MenuItemData('Cancel e-way bill', Icons.block, '/eway-bills/cancel'),
    MenuItemData('E-way bill register', Icons.list_alt, '/reports/eway-bill-register'),
    MenuItemData('Print e-way bill', Icons.print, '/eway-bills/print'),
  ]),
  MenuSection('E-invoice', [
    MenuItemData('Generate e-invoice', Icons.qr_code_2, '/e-invoices/generate'),
    MenuItemData('Cancel e-invoice', Icons.block, '/e-invoices/cancel'),
    MenuItemData('E-invoice register', Icons.list_alt, '/reports/e-invoice-register'),
  ]),
  MenuSection('Accounting voucher', [
    MenuItemData('Payment voucher', Icons.call_made, '/vouchers/payment'),
    MenuItemData('Receipt voucher', Icons.call_received, '/vouchers/receipt'),
    MenuItemData('Journal voucher', Icons.swap_horiz, '/vouchers/journal'),
    MenuItemData('Credit note without stock', Icons.trending_down, '/vouchers/credit_note?note=financial'),
    MenuItemData('Debit note without stock', Icons.trending_up, '/vouchers/debit_note?note=financial'),
    MenuItemData('Cash book', Icons.point_of_sale, '/reports/cash-book'),
    MenuItemData('Bank book', Icons.account_balance, '/reports/bank-book'),
  ]),
  MenuSection('GST expenses voucher', [
    MenuItemData('GST expenses voucher', Icons.payments, '/vouchers/gst_expense'),
    MenuItemData('Fixed asset GST voucher', Icons.chair, '/vouchers/asset_purchase'),
  ]),
];
