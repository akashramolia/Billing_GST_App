import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/access.dart';
import '../../../app/theme.dart';
import '../../../core/context/app_context.dart';
import '../../../core/files/pick_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/data/company.dart';
import '../../company/presentation/company_screens.dart';

/// "42 bills and vouchers, 18 ledgers, 25 products" of a backup file.
String backupContents(Map<String, dynamic> r) => [
  '${r.intOf('vouchers')} bills and vouchers',
  '${r.intOf('ledgers')} ledgers',
  '${r.intOf('products')} products',
].join(', ');

/// "Backup of Demo Traders, year 2026-27" / "…, all years".
String backupTitle(Map<String, dynamic> r) =>
    'Backup of ${r.str('company')}, ${r.str('kind') == 'year' ? 'year ${r.str('year')}' : 'all years'}';

/// Tools → Data backup and restore (APP-SET-06, APP-SET-08, web T-244): the whole company or one year.
/// A restore always makes a new company; nothing existing is changed.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key, this.only});

  /// `backup`, `backup-year`, `restore` or `restore-year` shows that step alone; null all of them.
  final String? only;
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  static const _maxBytes = 100 * 1024 * 1024;

  /// What is running now, shown under the buttons.
  String? _busy;

  ApiClient get _api => ref.read(apiClientProvider);
  CompanyScope get _scope => ref.read(companyScopeProvider);

  Future<void> _backup([FinancialYear? year]) async {
    setState(() => _busy = 'Making the backup…');
    try {
      final started = await _api.postData(_scope.path('/backup-export'), data: {'financial_year_id': ?year?.id});
      final id = started.intOrNull('export_id') ?? started.intOrNull('id');
      // Large backups finish in the background and can be downloaded later.
      final done = await _poll(
        () => _api.getData('/exports/$id'),
        (s) => s.strOrNull('url') != null || s.str('status') == 'failed',
        tries: 20,
      );
      if (!mounted) return;
      final url = done?.strOrNull('url');
      if (url == null) {
        showSnack(
          context,
          done == null
              ? 'The backup is still being made. Try again in a few minutes.'
              : 'The backup could not be made. Please try again.',
          error: done != null,
        );
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Backup ready'),
          content: SelectableText('Download link (valid 24 hours):\n$url'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _backupYear() async {
    final years = ref.read(appContextProvider).value?.years ?? const <FinancialYear>[];
    final year = await showModalBottomSheet<FinancialYear>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text('Which year?', style: Theme.of(c).textTheme.titleMedium)),
            for (final y in years) ListTile(title: Text(y.label), onTap: () => Navigator.pop(c, y)),
          ],
        ),
      ),
    );
    if (year != null) await _backup(year);
  }

  Future<void> _restore() async {
    final file = await pickLocalFile(['zip']);
    if (file == null || !mounted) return;
    if (await file.length() > _maxBytes) {
      if (mounted) showSnack(context, 'The file must be 100 MB or smaller', error: true);
      return;
    }
    setState(() => _busy = 'Checking the file…');
    try {
      final checked = await _api.upload(_scope.path('/restores'), 'file', file);
      if (!mounted) return;
      final name = await _askName(checked);
      if (name == null || !mounted) return;
      final path = _scope.path('/restores/${checked.intOf('id')}');
      setState(() => _busy = 'Restoring…');
      await _api.postData('$path/start', data: {'name': name});
      final done = await _poll(
        () => _api.getData(path),
        (s) => s.str('status') == 'done' || s.str('status') == 'failed',
        tries: 60,
      );
      if (!mounted) return;
      if (done?.str('status') == 'done') {
        final open = await confirmDialog(
          context,
          title: 'Restored as $name',
          message: '${backupContents(checked)}. Open the new company now?',
          confirmLabel: 'Open it',
        );
        await ref
            .read(appContextProvider.notifier)
            .reload(selectCompanyId: open ? done!.intOrNull('company_id') : null);
      } else {
        showSnack(
          context,
          done == null
              ? 'The restore is still running. The new company appears in your company list when it is done.'
              : done.str('error', 'The backup could not be restored.'),
          error: done != null,
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<String?> _askName(Map<String, dynamic> r) async {
    final name = TextEditingController(text: r.str('name', r.str('company')));
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(backupTitle(r)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${backupContents(r)}.\n\nIt is restored as a new company. Nothing in your present companies changes.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name of the new company'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty) Navigator.pop(c, name.text.trim());
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    name.dispose();
    return result;
  }

  /// Asks every 3 seconds until [ready]; null when it takes too long or the screen is closed.
  Future<Map<String, dynamic>?> _poll(
    Future<Map<String, dynamic>> Function() read,
    bool Function(Map<String, dynamic>) ready, {
    required int tries,
  }) async {
    for (var i = 0; i < tries; i++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted) return null;
      final s = await read();
      if (ready(s)) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final idle = _busy == null;
    bool shows(String step) => widget.only == null || widget.only == step;
    return Scaffold(
      appBar: CompanyAppBar(
        title: switch (widget.only) {
          'backup' => 'Company backup',
          'backup-year' => 'Yearly backup',
          'restore' => 'Company restore',
          'restore-year' => 'Yearly restore',
          _ => 'Data backup and restore',
        },
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (!idle)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(_busy!), const SizedBox(height: 8), const LinearProgressIndicator()],
              ),
            ),
          if (shows('backup') || shows('backup-year'))
            CardSection(
              'Backup',
              children: [
                if (shows('backup'))
                  NavRow(
                    icon: Icons.download_outlined,
                    title: 'Company backup',
                    subtitle: 'All years. You get a download link, valid for 24 hours',
                    onTap: idle ? _backup : null,
                  ),
                if (shows('backup-year'))
                  NavRow(
                    icon: Icons.calendar_month_outlined,
                    title: 'Yearly backup',
                    subtitle: 'One financial year, with its opening balances',
                    onTap: idle ? _backupYear : null,
                  ),
              ],
            ),
          if (ref.watch(accessProvider).isOwner && (shows('restore') || shows('restore-year')))
            CardSection(
              'Restore',
              color: AristoColors.orange,
              children: [
                NavRow(
                  icon: Icons.settings_backup_restore,
                  color: AristoColors.orange,
                  title: switch (widget.only) {
                    'restore' => 'Restore a company backup',
                    'restore-year' => 'Restore a yearly backup',
                    _ => 'Company or yearly restore',
                  },
                  subtitle: 'Choose a backup ZIP. It becomes a new company, nothing is overwritten',
                  onTap: idle ? _restore : null,
                ),
              ],
            ),
          const CardSection(
            'Automatic backup',
            color: Accents.green,
            children: [
              NavRow(
                icon: Icons.cloud_done_outlined,
                color: Accents.green,
                title: 'Daily backup is on',
                subtitle: 'All your data is also backed up on our server every day',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
