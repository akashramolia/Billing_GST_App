import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/env.dart';
import '../core/update/update_gate.dart';
import '../core/update/update_screen.dart';
import 'router.dart';
import 'theme.dart';
import 'theme_controller.dart';

class AristoApp extends ConsumerStatefulWidget {
  const AristoApp({super.key});

  @override
  ConsumerState<AristoApp> createState() => _AristoAppState();
}

class _AristoAppState extends ConsumerState<AristoApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Force-update check at startup and whenever the app comes back to the front.
    Future.microtask(() => ref.read(updateGateProvider.notifier).check());
    _lifecycle = AppLifecycleListener(onResume: () => ref.read(updateGateProvider.notifier).check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final update = ref.watch(updateGateProvider);
    return MaterialApp.router(
      title: Env.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(ref.watch(themeProvider)),
      routerConfig: router,
      // When the admin marks this version "update required", nothing else is reachable.
      builder: (context, child) => update != null ? UpdateScreen(info: update) : (child ?? const SizedBox()),
      locale: const Locale('en', 'IN'),
      supportedLocales: const [Locale('en', 'IN'), Locale('en')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
    );
  }
}
