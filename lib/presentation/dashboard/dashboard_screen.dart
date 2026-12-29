import 'package:flutter/material.dart';
import '../persons/people_screen.dart';
import '../bank/bank_screen.dart';
import '../account/entry_form.dart';
import '../../domain/models.dart';
import '../../core/utils/jalali_utils.dart';
import '../../core/money.dart';
import 'package:go_router/go_router.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/ui.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _addProfile(BuildContext context, WidgetRef ref) async {
    var name = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('پروفایل جدید'),
        content: TextField(autofocus: true, onChanged: (v) => name = v),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('ذخیره')),
        ],
      ),
    );
    if (ok != true || name.trim().isEmpty) return;
    try {
      final id = await ref.read(profileRepositoryProvider).add(name);
      await ref.read(selectedProfileIdProvider.notifier).select(id);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('این نام قبلاً استفاده شده است')));
    }
  }

  void _quickEntry(BuildContext context, WidgetRef ref) {
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
    useRootNavigator: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, setState) => Consumer(builder: (_, ref, _) {
          final people =
              ref.watch(personsProvider(query)).value ?? const <Person>[];
          return ListView(padding: const EdgeInsets.all(16), children: [
            TextField(
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'برای چه کسی؟'),
                onChanged: (v) => setState(() => query = v)),
            if (people.isEmpty)
              const EmptyState(Icons.person_search, 'کسی پیدا نشد'),
            for (final p in people)
              ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(p.name),
                  onTap: () {
                    Navigator.pop(sheet);
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => EntryForm(personId: p.id)));
                  }),
          ]);
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider).value ?? [];
    final active = ref.watch(activeProfileProvider);
    final units = ref.watch(unitsProvider);
    final totals =
        ref.watch(totalsProvider((personId: null, from: null, to: null)))
            .value;
    final rows = ref.watch(reportProvider((from: null, to: null))).value ??
        const <ReportRow>[];
    final accounts = ref.watch(bankAccountsProvider).value ?? const [];
    final text = Theme.of(context).textTheme;

    final dueList = [
      for (final r in rows)
        if (!r.entry.done) r
    ]..sort((a, b) => a.entry.date.compareTo(b.entry.date));
    // Grouped by currency, largest balance first.
    final banks = [...accounts]..sort((a, b) {
        final kind = a.$1.kind.index.compareTo(b.$1.kind.index);
        return kind != 0 ? kind : b.$2.compareTo(a.$2);
      });
    Widget quick(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Glass(
              radius: 20,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                  child: Column(children: [
                    Icon(icon, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 8),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, maxLines: 1)),
                  ]),
                ),
              ),
            ),
          ),
        );
    Widget title(String value) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
        child: Text(value, style: text.titleMedium));

    return GlassScaffold(
      appBar: AppBar(
        title: Text(active?.name ?? 'حسابداری'),
        actions: [
          IconButton(
              tooltip: 'نمایش / پنهان کردن مبالغ',
              icon: Icon(units.hidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
              onPressed: () =>
                  ref.read(unitsProvider.notifier).toggleHidden()),
          PopupMenuButton<int>(
            icon: const Icon(Icons.switch_account),
            tooltip: 'تغییر پروفایل',
            onSelected: (id) => id == -1
                ? _addProfile(context, ref)
                : ref.read(selectedProfileIdProvider.notifier).select(id),
            itemBuilder: (_) => [
              for (final p in profiles)
                CheckedPopupMenuItem(
                    value: p.id,
                    checked: p.id == active?.id,
                    child: Text(p.name)),
              const PopupMenuItem(value: -1, child: Text('پروفایل جدید…')),
            ],
          ),
        ],
      ),
      body: PageBody(children: [
        Text('امروز ${faDigits(todayJalali())}', style: text.bodyMedium),
        const SizedBox(height: 12),
        Row(children: [
          quick(Icons.add_card, 'تراکنش', () => _quickEntry(context, ref)),
          if (active != null)
            quick(Icons.person_add_alt, 'شخص جدید',
                () => editPerson(context, ref, profileId: active.id)),
          quick(Icons.account_balance, 'بانک', () => context.go('/bank')),
          quick(Icons.insights, 'گزارش', () => context.go('/reports')),
        ]),
        const SizedBox(height: 16),
        if (totals != null) SummaryGrid(totals.cast()),
        if (banks.isNotEmpty) ...[
          title('حساب‌های بانکی'),
          Card(
            child: Column(children: [
              for (final (account, balance) in banks)
                ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text(account.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(
                        units.format(account.kind.currency, balance),
                        style: text.titleMedium),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => BankDetail(account)))),
            ]),
          ),
        ],
        if (dueList.isNotEmpty) ...[
          title('سررسیدهای پیش رو'),
          _Upcoming(dueList),
        ],
      ]),
    );
  }
}

/// Three at a time, with a "..." button for the next three.
class _Upcoming extends StatefulWidget {
  const _Upcoming(this.rows);
  final List<ReportRow> rows;
  @override
  State<_Upcoming> createState() => _UpcomingState();
}

class _UpcomingState extends State<_Upcoming> {
  int count = 3;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (:entry, :person) in widget.rows.take(count))
          EntryCard(
              title: person.name,
              entry: entry,
              onTap: () => context.go('/people/${person.id}')),
        if (count < widget.rows.length)
          IconButton.filledTonal(
              tooltip: 'نمایش بیشتر',
              icon: const Icon(Icons.more_horiz),
              onPressed: () => setState(() => count += 3)),
      ]);
}
