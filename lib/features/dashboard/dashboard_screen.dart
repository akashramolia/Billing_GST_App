import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/access.dart';
import '../../core/context/app_context.dart';
import '../../core/money/money.dart';
import '../../core/network/api_client.dart';
import '../../core/network/json.dart';
import '../../app/theme.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/ui.dart';
import '../company/presentation/company_screens.dart';

/// `GET /companies/{c}/dashboard?fy=` → `{tiles, charts: {monthly_sales, monthly_gst}, low_stock}`.
final dashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final scope = ref.watch(companyScopeProvider);
  return ref.watch(apiClientProvider).getData(scope.path('/dashboard'), query: scope.fyParam);
});

/// Dashboard KPIs, charts, low stock and quick actions (APP-DSH-01..03).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A role without the figures still gets its quick actions.
    if (!ref.watch(accessProvider).can('dashboard.view')) {
      return Scaffold(
        appBar: const CompanyAppBar(title: 'Dashboard'),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: const [
            _QuickActions(),
            SizedBox(
              height: 240,
              child: EmptyView(
                icon: Icons.waving_hand_outlined,
                message: 'Welcome. Open your screens from the tabs below.',
              ),
            ),
          ],
        ),
      );
    }
    final value = ref.watch(dashboardProvider);
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Dashboard'),
      body: AsyncView<Map<String, dynamic>>(
        value: value,
        onRetry: () => ref.invalidate(dashboardProvider),
        builder: (d) => RefreshIndicator(
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: DashboardBody(data: d),
        ),
      ),
    );
  }
}

/// The dashboard's scrolling body, for a loaded `/dashboard` response.
class DashboardBody extends StatelessWidget {
  const DashboardBody({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    // API sends tiles as [{key, label, value}]; accept a plain map too.
    final rawTiles = data['tiles'];
    final tiles = rawTiles is List
        ? {for (final t in rawTiles.whereType<Map>()) '${t['key']}': t['value']}
        : (data.mapOrNull('tiles') ?? data);
    // Optional second line per tile, e.g. debit notes under Total purchase (Akash 21 Dec).
    final subs = rawTiles is List
        ? {
            for (final t in rawTiles.whereType<Map>())
              if (t['sub'] != null && '${t['sub']}'.isNotEmpty) '${t['key']}': '${t['sub']}',
          }
        : const <String, String>{};
    final charts = data.mapOrNull('charts') ?? const <String, dynamic>{};
    final lowStock = data.listOfMaps('low_stock');
    Decimal m(String k, [String? alt]) =>
        tiles.decOrNull(k) ?? (alt == null ? null : tiles.decOrNull(alt)) ?? Decimal.zero;
    int n(String k, [String? alt]) => tiles.intOrNull(k) ?? (alt == null ? null : tiles.intOrNull(alt)) ?? 0;
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 1100 ? 4 : (width >= 700 ? 3 : 2);

    final kpis = <_Kpi>[
      _Kpi("Today's sales", formatInr(m('today_sales')), Icons.today, '/reports/sales-register'),
      _Kpi(
        'This month sales',
        formatInr(m('month_sales', 'monthly_sales')),
        Icons.calendar_month,
        '/reports/sales-summary-monthly',
      ),
      _Kpi(
        'Total purchase',
        formatInr(m('total_purchase', 'fy_purchase')),
        Icons.shopping_cart,
        '/reports/purchase-register',
        sub: subs['total_purchase'],
      ),
      _Kpi(
        'Net GST payable',
        formatInr(m('gst_payable', 'total_gst')),
        Icons.account_balance,
        '/reports/gst-rate-wise',
      ),
      _Kpi('Receivables', formatInr(m('receivables')), Icons.call_received, '/reports/outstanding-customer'),
      _Kpi('Payables', formatInr(m('payables')), Icons.call_made, '/reports/outstanding-supplier'),
      _Kpi(
        'Cash + bank',
        formatInr(m('cash_bank_balance', 'cash_bank')),
        Icons.account_balance_wallet,
        '/reports/cash-book',
      ),
      _Kpi('Customers', '${n('customers', 'total_customers')}', Icons.people, '/clients'),
      _Kpi('Suppliers', '${n('suppliers', 'total_suppliers')}', Icons.local_shipping, '/suppliers'),
      _Kpi('Products', '${n('products', 'total_products')}', Icons.inventory_2, '/products'),
      _Kpi(
        'Low stock',
        '${n('low_stock_count', 'low_stock')}',
        Icons.warning_amber,
        '/products?low_stock=1',
        alert: n('low_stock_count', 'low_stock') > 0,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const _QuickActions(),
        const SectionTitle('Key numbers', padding: EdgeInsets.fromLTRB(4, 14, 4, 8)),
        GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.9,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [for (final (i, k) in kpis.indexed) _KpiCard(k, Accents.at(context, i < 4 ? 0 : (i < 7 ? 1 : 2)))],
        ),
        const SizedBox(height: 16),
        _ChartCard(title: 'Monthly sales', rows: charts.listOfMaps('monthly_sales'), series: const [('sales', null)]),
        const SizedBox(height: 12),
        _ChartCard(
          title: 'Monthly GST',
          rows: charts.listOfMaps('monthly_gst'),
          series: const [('cgst', 'CGST'), ('sgst', 'SGST'), ('igst', 'IGST')],
        ),
        if (lowStock.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.warning_amber, color: Theme.of(context).colorScheme.error),
                  title: const Text('Low stock'),
                  trailing: TextButton(
                    onPressed: () => context.push('/products?low_stock=1'),
                    child: const Text('View all'),
                  ),
                ),
                for (final p in lowStock.take(10))
                  ListTile(
                    dense: true,
                    title: Text(p.str('name', p.str('product_name'))),
                    trailing: Text(
                      '${formatQty(p.decOrNull('qty') ?? p.dec('current_stock'))} / min ${formatQty(p.decOrNull('min_stock_alert') ?? p.dec('min_stock'))} ${p.str('unit_code', p.str('unit'))}',
                    ),
                    onTap: (p.intOrNull('product_id') ?? p.intOrNull('id')) == null
                        ? null
                        : () => context.push('/products/${p.intOrNull('product_id') ?? p.intOf('id')}'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _Kpi {
  const _Kpi(this.label, this.value, this.icon, this.route, {this.alert = false, this.sub});
  final String? sub;
  final String label;
  final String value;
  final IconData icon;
  final String route;
  final bool alert;
}

class _KpiCard extends ConsumerWidget {
  const _KpiCard(this.k, this.color);
  final _Kpi k;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Outlined, colour only on the icon and value (APP-UI-01); low stock shows a red border, not a red box.
    final c = k.alert ? Accents.red : color;
    return OutlineCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(12),
      borderColor: k.alert ? Accents.red.withValues(alpha: .45) : null,
      onTap: ref.watch(accessProvider).canOpen(k.route) ? () => context.push(k.route) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconBadge(k.icon, color: c, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  k.label,
                  style: theme.textTheme.labelMedium?.copyWith(color: AristoColors.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          // Value and its optional second line shrink together so the card never overflows.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    k.value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: k.alert ? Accents.red : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (k.sub != null)
                    Text(k.sub!, style: theme.textTheme.labelSmall?.copyWith(color: AristoColors.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final actions = [
      ('New sale', Icons.receipt_long, '/vouchers/sales/new', Theme.of(context).colorScheme.primary),
      ('Purchase', Icons.shopping_cart, '/vouchers/purchase/new', AristoColors.orange),
      ('Receipt', Icons.call_received, '/vouchers/receipt/new', Accents.green),
      ('Payment', Icons.call_made, '/vouchers/payment/new', Accents.red),
      ('Add client', Icons.person_add, '/clients/new', Accents.purple),
      ('Add product', Icons.add_box, '/products/new', Accents.teal),
    ].where((a) => access.canOpen(a.$3)).toList();
    if (actions.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final a in actions)
            SizedBox(
              width: 88,
              child: OutlineCard(
                margin: const EdgeInsets.only(right: 8),
                radius: 12,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                onTap: () => context.push(a.$3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconBadge(a.$2, color: a.$4, size: 34),
                    const SizedBox(height: 5),
                    Flexible(
                      child: Text(
                        a.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bar chart by month (Apr→Mar). Multiple series are stacked.
class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.rows, required this.series});
  final String title;
  final List<Map<String, dynamic>> rows;
  final List<(String, String?)> series;

  static String _compact(double v) {
    if (v >= 1e7) return '${(v / 1e7).toStringAsFixed(1)}Cr';
    if (v >= 1e5) return '${(v / 1e5).toStringAsFixed(1)}L';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = [theme.colorScheme.primary, theme.colorScheme.tertiary, theme.colorScheme.secondary];
    // Doubles are used only for drawing the chart (RULES §3.8).
    double val(Map<String, dynamic> r, String k) => double.tryParse(r.str(k, r.str('total', '0'))) ?? 0;
    final maxY = rows.isEmpty
        ? 1.0
        : rows.map((r) => series.fold<double>(0, (a, s) => a + val(r, s.$1))).reduce((a, b) => a > b ? a : b);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
                if (series.length > 1)
                  for (var i = 0; i < series.length; i++) ...[
                    Container(width: 10, height: 10, color: colors[i % colors.length]),
                    Padding(padding: const EdgeInsets.only(left: 4, right: 8), child: Text(series[i].$2 ?? '')),
                  ],
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: rows.isEmpty
                  ? const Center(child: Text('No data yet'))
                  : BarChart(
                      BarChartData(
                        maxY: maxY <= 0 ? 1 : maxY * 1.15,
                        gridData: const FlGridData(drawVerticalLine: false),
                        borderData: FlBorderData(show: false),
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                              '${rows[group.x].str('month', rows[group.x].str('label'))}\n${formatInr(dec(rod.toY.toStringAsFixed(2)))}',
                              TextStyle(color: theme.colorScheme.onInverseSurface),
                            ),
                          ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(),
                          rightTitles: const AxisTitles(),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 44,
                              getTitlesWidget: (v, _) => Text(_compact(v), style: theme.textTheme.labelSmall),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (v, _) {
                                final i = v.toInt();
                                if (i < 0 || i >= rows.length) return const SizedBox.shrink();
                                final label = rows[i].str('month', rows[i].str('label'));
                                return Text(
                                  label.length > 3 ? label.substring(0, 3) : label,
                                  style: theme.textTheme.labelSmall,
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          for (var i = 0; i < rows.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                () {
                                  double acc = 0;
                                  final stack = <BarChartRodStackItem>[];
                                  for (var s = 0; s < series.length; s++) {
                                    final v = val(rows[i], series[s].$1);
                                    stack.add(BarChartRodStackItem(acc, acc + v, colors[s % colors.length]));
                                    acc += v;
                                  }
                                  return BarChartRodData(
                                    toY: acc,
                                    width: 14,
                                    color: colors.first,
                                    rodStackItems: series.length > 1 ? stack : const [],
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                                  );
                                }(),
                              ],
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
