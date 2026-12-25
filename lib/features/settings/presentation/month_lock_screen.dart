import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui.dart';
import '../../company/presentation/company_screens.dart';
import '../data/month_lock.dart';

/// Lock bills month by month (APP-SET-07). The server says who may unlock (business owner and admin).
class MonthLockScreen extends ConsumerWidget {
  const MonthLockScreen({super.key});

  Future<void> _change(BuildContext context, WidgetRef ref, MonthRow m, MonthLocks all) async {
    final lock = !m.isLocked;
    final ok = await confirmDialog(
      context,
      title: '${lock ? 'Lock' : 'Unlock'} ${m.label}?',
      message: lock
          ? 'No bill or voucher dated in this month can be added, edited, cancelled or deleted. '
                '${all.canUnlock ? 'You can unlock it later.' : all.unlockHint ?? 'Only an admin can unlock it.'}'
          : 'Bills and vouchers of this month can be changed again.',
      confirmLabel: lock ? 'Lock' : 'Unlock',
    );
    if (!ok || !context.mounted) return;
    final repo = ref.read(monthLockRepositoryProvider);
    await runWithProgress(
      context,
      () => (lock ? repo.lock(m.month) : repo.unlock(m.month)).then((_) => true),
      success: '${m.label} ${lock ? 'locked' : 'unlocked'}',
    );
    ref.invalidate(monthLocksProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: AristoColors.muted);
    return Scaffold(
      appBar: const CompanyAppBar(title: 'Month lock'),
      body: AsyncView<MonthLocks>(
        value: ref.watch(monthLocksProvider),
        onRetry: () => ref.invalidate(monthLocksProvider),
        builder: (all) => RefreshIndicator(
          onRefresh: () => ref.refresh(monthLocksProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Text(
                  'Once a month is locked, its bills and vouchers can be opened, printed and shared but not changed. '
                  '${all.canUnlock ? '' : all.unlockHint ?? 'Only an admin can unlock a month.'}',
                  style: muted,
                ),
              ),
              CardSection(
                'Months',
                count: all.months.length,
                children: [
                  for (final m in all.months)
                    NavRow(
                      icon: m.isLocked ? Icons.lock_outline : Icons.lock_open_outlined,
                      color: m.isLocked ? Accents.red : Accents.green,
                      title: m.label,
                      subtitle: [
                        '${m.salesCount} sales bills · ${m.vouchersCount} vouchers',
                        if (m.isLocked)
                          'Locked${m.lockedBy == null ? '' : ' by ${m.lockedBy}'}'
                              '${m.lockedAt == null ? '' : ' on ${displayDate(m.lockedAt)}'}',
                      ].join('\n'),
                      trailing: m.isLocked && !all.canUnlock
                          ? const StatusPill('LOCKED', color: Accents.red)
                          : TextButton(
                              onPressed: () => _change(context, ref, m, all),
                              child: Text(m.isLocked ? 'Unlock' : 'Lock'),
                            ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Text(
                      'Total: ${all.salesCount} sales bills · ${all.vouchersCount} vouchers · ${all.lockedCount} locked',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
