import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/auth/access.dart';
import '../core/auth/session.dart';
import '../core/context/app_context.dart';
import '../core/widgets/states.dart';
import '../features/admin/presentation/admin_screens.dart';
import '../features/auth/presentation/auth_screens.dart';
import '../features/company/presentation/company_form_screen.dart';
import '../features/company/presentation/company_screens.dart';
import '../features/home/home_shell.dart';
import '../features/home/menus.dart';
import 'routes_business.dart';

/// Bridges Riverpod state changes to GoRouter refreshes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(sessionProvider, (_, _) => notifyListeners());
    ref.listen(appContextProvider, (_, _) => notifyListeners());
  }
}

const _publicPaths = {'/login', '/register', '/forgot-password'};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final session = ref.read(sessionProvider);
      if (session.isLoading && !session.hasValue) return loc == '/splash' ? null : '/splash';
      if (session.hasError && !session.hasValue) return loc == '/splash' ? null : '/splash';
      final user = session.value;
      if (user == null) return _publicPaths.contains(loc) ? null : '/login';

      // Platform admin (not viewing a subscriber): admin area only.
      final isAdminPath = loc == '/admin' || loc.startsWith('/admin/');
      if (user.isPlatformAdmin && !user.isImpersonated) return isAdminPath ? null : '/admin';
      if (isAdminPath) return '/dashboard';

      final ctx = ref.read(appContextProvider);
      if (!ctx.hasValue) return loc == '/splash' ? null : '/splash';
      final ready = ctx.requireValue.ready;
      if (!ready) {
        if (loc == '/select-company' || loc == '/companies/new') return null;
        if (ctx.requireValue.company != null) return loc == '/splash' ? null : '/splash';
        return '/select-company';
      }
      if (_publicPaths.contains(loc) || loc == '/splash' || loc == '/select-company') return '/dashboard';
      final path = state.uri.path;
      final access = ref.read(accessProvider);
      final allowed = switch (state.uri.pathSegments) {
        ['companies', 'new'] => ref.read(mayCreateCompanyProvider),
        // Each company in the list has its own rights.
        ['companies', final id, 'edit'] =>
          (ctx.requireValue.companies.where((c) => '${c.id}' == id).firstOrNull?.access ?? access).canOpen(path),
        _ => access.canOpen(path),
      };
      return allowed ? null : '/no-access';
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashGate()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/select-company', builder: (_, _) => const SelectCompanyScreen()),
      GoRoute(path: '/no-access', builder: (_, _) => const NoAccessScreen()),
      GoRoute(path: '/companies', builder: (_, _) => const CompanyListScreen()),
      GoRoute(path: '/companies/new', builder: (_, _) => const CompanyFormScreen()),
      GoRoute(
        path: '/companies/:id/edit',
        builder: (_, s) => CompanyFormScreen(companyId: int.parse(s.pathParameters['id']!)),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/dashboard', builder: (_, _) => dashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/masters',
                builder: (_, _) => const MenuScreen(title: 'Masters', sections: mastersMenu),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vouchers',
                builder: (_, _) => const MenuScreen(title: 'Billing & vouchers', sections: vouchersMenu),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/reports', builder: (_, _) => reportsMenuScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (_, _) => settingsScreen())],
          ),
        ],
      ),
      ...businessRoutes,
      ...adminRoutes,
    ],
  );
});

/// Shown for a screen the user's role does not open (APP-USR-01).
class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const EmptyView(
      icon: Icons.lock_outline,
      message: 'Your role does not allow this screen.\nAsk the owner of the business if you need it.',
    ),
  );
}

/// Splash: loading, or an error with retry (server unreachable).
class _SplashGate extends ConsumerWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.hasError && !session.hasValue) {
      return SplashScreen(error: session.error, onRetry: () => ref.invalidate(sessionProvider));
    }
    final ctx = ref.watch(appContextProvider);
    if (ctx.hasError) {
      return Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(icon: const Icon(Icons.logout), onPressed: () => ref.read(sessionProvider.notifier).logout()),
          ],
        ),
        body: SplashScreen(error: ctx.error, onRetry: () => ref.invalidate(appContextProvider)).build(context, ref),
      );
    }
    final c = ctx.value;
    if (c != null && c.company != null && c.fy == null) {
      return const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This company has no financial year yet. Please create one from the web panel or contact support.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return const SplashScreen();
  }
}
