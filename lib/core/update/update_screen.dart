import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_gate.dart';

/// Blocking page: this app version was marked "update required" by the admin (APP-UPD-02).
class UpdateScreen extends ConsumerWidget {
  const UpdateScreen({super.key, required this.info});
  final UpdateRequired info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/branding/logo_full.png',
                      height: 64,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                    const SizedBox(height: 32),
                    Icon(Icons.system_update, size: 72, color: theme.colorScheme.primary),
                    const SizedBox(height: 16),
                    Text('Update required', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    Text(
                      info.message ?? 'This version of the app is no longer supported. Please update to the latest version to continue.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (AppVersion.name.isNotEmpty) 'Your version: ${AppVersion.name}',
                        if (info.latestVersion != null) 'Latest: ${info.latestVersion}',
                      ].join('   ·   '),
                      style: TextStyle(color: theme.colorScheme.outline),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.download),
                        label: const Text('Update app'),
                        onPressed: () => launchUrl(Uri.parse(info.url), mode: LaunchMode.externalApplication),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => ref.read(updateGateProvider.notifier).check(),
                      child: const Text('I have updated, check again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
