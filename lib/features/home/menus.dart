import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<MenuSection> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CompanyAppBar(title: title),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          for (final (n, s) in sections.indexed) ...[
            SectionTitle(s.title, color: Accents.at(context, n), count: s.items.length),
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
  ]),
  MenuSection('Business', [MenuItemData('Companies', Icons.business, '/companies')]),
];

const vouchersMenu = [
  MenuSection('Sales', [MenuItemData('Sales invoice', Icons.receipt_long, '/vouchers/sales')]),
  MenuSection('Purchase', [MenuItemData('Purchase invoice', Icons.shopping_cart, '/vouchers/purchase')]),
  MenuSection('Credit / debit note', [
    MenuItemData('Credit note with stock', Icons.assignment_return, '/vouchers/credit_note?note=item'),
    MenuItemData('Debit note with stock', Icons.assignment_returned, '/vouchers/debit_note?note=item'),
  ]),
  MenuSection('Accounting voucher', [
    MenuItemData('Payment voucher', Icons.call_made, '/vouchers/payment'),
    MenuItemData('Receipt voucher', Icons.call_received, '/vouchers/receipt'),
    MenuItemData('Journal voucher', Icons.swap_horiz, '/vouchers/journal'),
    MenuItemData('Credit note without stock', Icons.trending_down, '/vouchers/credit_note?note=financial'),
    MenuItemData('Debit note without stock', Icons.trending_up, '/vouchers/debit_note?note=financial'),
  ]),
];
