import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/files/file_service.dart';
import 'core/update/update_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppVersion.load();
  final container = ProviderContainer(
    // Failures are shown with a Retry button; no silent automatic retries.
    retry: (_, _) => null,
  );
  container.read(fileServiceProvider).clearTemp(olderThan: const Duration(hours: 24));
  runApp(UncontrolledProviderScope(container: container, child: const AristoApp()));
}
