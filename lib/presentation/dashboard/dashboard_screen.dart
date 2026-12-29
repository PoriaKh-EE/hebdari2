import 'package:flutter/material.dart';
import '../shared/balances.dart';
import '../persons/people_screen.dart';
import '../bank/bank_screen.dart';
import '../account/entry_form.dart';
import '../../domain/models.dart';
import '../../domain/enums.dart';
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

    final nets = openNets(rows);
    final people = {for (final r in rows) r.person.id: r.person};
    final bank = <Currency, double>{};
    for (final (account, balance) in accounts) {
      final c = account.kind.currency;
      bank[c] = (bank[c] ?? 0) + balance;
    }

    Widget quick(IconData icon, String label, VoidCallback onTap) => SizedBox(
          width: 100,
          child: Glass(
            radius: 20,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(children: [
                  Icon(icon, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text(label, textAlign: TextAlign.center),
                ]),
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
        Wrap(spacing: 10, runSpacing: 10, children: [
          quick(Icons.add_card, 'تراکنش', () => _quickEntry(context, ref)),
          if (active != null)
            quick(Icons.person_add_alt, 'شخص جدید',
                () => editPerson(context, ref, profileId: active.id)),
          quick(Icons.account_balance, 'بانک', () => context.go('/bank')),
          quick(Icons.insights, 'گزارش', () => context.go('/reports')),
        ]),
        const SizedBox(height: 16),
        if (totals != null) SummaryGrid(totals.cast()),
        if (bank.isNotEmpty) ...[
          title('موجودی بانک‌ها'),
          Card(
            child: Column(children: [
              for (final MapEntry(:key, :value) in bank.entries)
                ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text(units.name(key)),
                    trailing: Text(units.format(key, value),
                        style: text.titleMedium)),
            ]),
          ),
        ],
        if (nets.isNotEmpty) ...[
          title('حساب‌های باز'),
          for (final MapEntry(:key, :value) in nets.entries.take(5))
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(people[key]!.name),
                subtitle: Text([
                  for (final MapEntry(key: c, value: net) in value.entries)
                    '${units.format(c, net.abs())} ${net < 0 ? 'بدهی' : 'بستانکاری'}'
                ].join('  •  ')),
                onTap: () => context.go('/people/$key'),
              ),
            ),
        ],
        if (rows.isNotEmpty) ...[
          title('آخرین تراکنش‌ها'),
          for (final (:entry, :person) in rows.take(5))
            EntryCard(
                title: person.name,
                entry: entry,
                onTap: () => context.go('/people/${person.id}')),
        ],
      ]),
    );
  }
}
