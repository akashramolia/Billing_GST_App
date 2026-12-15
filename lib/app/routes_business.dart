import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Business routes (masters, vouchers, reports, settings sub-pages).
/// Filled in as modules are built.
final List<RouteBase> businessRoutes = [];

Widget dashboardScreen() => const _Todo('Dashboard');
Widget reportsMenuScreen() => const _Todo('Reports');
Widget settingsScreen() => const _Todo('Settings');

class _Todo extends StatelessWidget {
  const _Todo(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: const SizedBox(),
  );
}
