import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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

/// Grid/list menu used by the Masters, Vouchers and Reports tabs.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<MenuSection> sections;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 700;
    return Scaffold(
      appBar: CompanyAppBar(title: title),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          for (final s in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                s.title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            if (wide)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Wrap(children: [for (final i in s.items) SizedBox(width: 340, child: _tile(context, i))]),
              )
            else
              for (final i in s.items) _tile(context, i),
          ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, MenuItemData i) => ListTile(
    leading: Icon(i.icon),
    title: Text(i.title),
    subtitle: i.subtitle == null ? null : Text(i.subtitle!),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(i.route),
  );
}

const mastersMenu = [
  MenuSection('Masters', [
    MenuItemData('Companies', Icons.business, '/companies'),
    MenuItemData('Clients', Icons.people, '/clients', subtitle: 'Customers (Sundry Debtors)'),
    MenuItemData('Suppliers', Icons.local_shipping, '/suppliers', subtitle: 'Sundry Creditors'),
    MenuItemData('Products', Icons.inventory_2, '/products'),
    MenuItemData('Product categories', Icons.category, '/categories'),
    MenuItemData('Accounting groups', Icons.account_tree, '/groups'),
    MenuItemData('Ledgers', Icons.menu_book, '/ledgers'),
  ]),
];

const vouchersMenu = [
  MenuSection('Billing', [
    MenuItemData('Sales invoices', Icons.receipt_long, '/vouchers/sales'),
    MenuItemData('Purchases', Icons.shopping_cart, '/vouchers/purchase'),
  ]),
  MenuSection('Accounting', [
    MenuItemData('Receipts', Icons.call_received, '/vouchers/receipt'),
    MenuItemData('Payments', Icons.call_made, '/vouchers/payment'),
    MenuItemData('Journals', Icons.swap_horiz, '/vouchers/journal'),
    MenuItemData('Credit notes', Icons.assignment_return, '/vouchers/credit_note', subtitle: 'Sales returns'),
    MenuItemData('Debit notes', Icons.assignment_returned, '/vouchers/debit_note', subtitle: 'Purchase returns'),
  ]),
];
