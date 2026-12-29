import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/money.dart';
import '../../core/options.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/jalali_utils.dart';
import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../../data/repositories/bank_repository.dart';
import '../../domain/enums.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/amount_field.dart';
import '../shared/glass.dart';
import '../shared/ui.dart';
import '../account/account_screen.dart';
import '../account/settle_sheet.dart'; // for settlementProvider

final bankRepositoryProvider =
    Provider((ref) => BankRepository(ref.watch(databaseProvider)));

final bankAccountsProvider = StreamProvider.autoDispose((ref) {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return Stream.value(const <AccountBalance>[]);
  return ref.watch(bankRepositoryProvider).watchAccounts(
      ref.watch(optionsProvider).sharedBanks ? null : profile.id);
});

final settlementMovesProvider = StreamProvider.autoDispose(
    (ref) => ref.watch(bankRepositoryProvider).watchSettlementMoves());

final bankMovesProvider = StreamProvider.autoDispose.family(
    (ref, int id) => ref.watch(bankRepositoryProvider).watchMoves(id));

const _icons = {
  AccountKind.rial: Icons.account_balance,
  AccountKind.usd: Icons.attach_money,
  AccountKind.gold: Icons.diamond_outlined,
};

Future<bool> _ask(BuildContext context, String title, Widget content) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: content,
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('تأیید')),
          ]),
    ) ??
    false;

class BankScreen extends ConsumerWidget {
  const BankScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref, int profileId) async {
    var name = '';
    var kind = AccountKind.rial;
    final ok = await _ask(
        context,
        'حساب جدید',
        StatefulBuilder(
          builder: (_, setState) => Column(children: [
            TextField(
                decoration: const InputDecoration(labelText: 'نام حساب'),
                onChanged: (v) => name = v),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final k in AccountKind.values)
                ChoiceChip(
                    label: Text(k.label),
                    selected: kind == k,
                    onSelected: (_) => setState(() => kind = k)),
            ]),
          ]),
        ));
    if (ok && name.trim().isNotEmpty) {
      await ref.read(bankRepositoryProvider).addAccount(profileId, name, kind);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final accounts = ref.watch(bankAccountsProvider).value ?? const [];
    final units = ref.watch(unitsProvider);
    return GlassScaffold(
      appBar: AppBar(title: const Text('حساب‌های بانکی')),
      floatingActionButton: profile == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'addBank',
              onPressed: () => _add(context, ref, profile.id),
              icon: const Icon(Icons.add),
              label: const Text('حساب جدید')),
      body: PageBody(children: [
        if (accounts.isEmpty)
          const EmptyState(Icons.account_balance_outlined, 'حسابی ثبت نشده'),
        for (final (account, balance) in accounts)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(child: Icon(_icons[account.kind])),
              title: Text(account.name),
              subtitle: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(units.format(account.kind.currency, balance),
                      maxLines: 1,
                      style: Theme.of(context).textTheme.headlineSmall)),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => BankDetail(account))),
            ),
          ),
      ]),
    );
  }
}

class BankDetail extends ConsumerStatefulWidget {
  const BankDetail(this.account, {super.key});
  final BankAccount account;
  @override
  ConsumerState<BankDetail> createState() => _BankDetailState();
}

class _BankDetailState extends ConsumerState<BankDetail> {
  late var name = widget.account.name;
  int filter = 0; // 0 all, 1 deposits, -1 withdrawals

  Currency get currency => widget.account.kind.currency;
  Units get units => ref.read(unitsProvider);
  BankRepository get repo => ref.read(bankRepositoryProvider);

  /// Asks for an amount and a note; returns the amount in stored units.
  Future<(double, String)?> _input(String title,
      {double? initial, String note = '', Widget? extra}) async {
    var amount = initial == null ? '' : '${units.shown(currency, initial)}';
    var text = note;
    final ok = await _ask(
        context,
        title,
        Column(children: [
          if (extra != null) ...[extra, const SizedBox(height: 12)],
          AmountField(
              unit: units.name(currency),
              initial: initial == null ? null : units.shown(currency, initial),
              onChanged: (v) => amount = v),
          const SizedBox(height: 12),
          TextFormField(
              initialValue: note,
              decoration: const InputDecoration(
                  labelText: 'توضیحات', prefixIcon: Icon(Icons.notes)),
              onChanged: (v) => text = v),
        ]));
    if (!ok || amount.isEmpty) return null;
    return (units.stored(currency, parseAmount(amount)), text);
  }

  Future<void> _move(int sign) async {
    final r = await _input(sign > 0 ? 'واریز' : 'برداشت');
    if (r != null && r.$1 > 0) {
      await repo.addMove(widget.account.id, todayJalali(), sign * r.$1, r.$2);
    }
  }

  /// The difference is saved as its own entry, so history is kept.
  Future<void> _setBalance(double balance) async {
    final r = await _input('تنظیم موجودی', initial: balance.abs());
    if (r == null || r.$1 == balance) return;
    await repo.addMove(
        widget.account.id,
        todayJalali(),
        r.$1 - balance,
        'اصلاح موجودی از ${units.plain(currency, balance)} به ${units.plain(currency, r.$1)} ${r.$2}');
  }

  Future<void> _edit(BankMove m) async {
    final r = await _input('ویرایش گردش',
        initial: m.amount.abs(), note: m.description);
    if (r == null || r.$1 <= 0) return;
    final changed = r.$1 != m.amount.abs();
    await repo.editMove(
        m.id,
        m.date,
        m.amount.sign * r.$1,
        changed
            ? '${r.$2} (مبلغ قبلی: ${units.plain(currency, m.amount.abs())})'
            : r.$2);
  }

  Future<void> _transfer() async {
    final targets = [
      for (final (a, _)
          in ref.read(bankAccountsProvider).value ?? const <AccountBalance>[])
        if (a.id != widget.account.id && a.kind == widget.account.kind) a
    ];
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حساب دیگری از همین نوع وجود ندارد')));
      return;
    }
    var target = targets.first;
    final r = await _input('انتقال',
        extra: DropdownButtonFormField<BankAccount>(
          initialValue: target,
          decoration: const InputDecoration(labelText: 'به حساب'),
          items: [
            for (final a in targets)
              DropdownMenuItem(value: a, child: Text(a.name)),
          ],
          onChanged: (v) => target = v!,
        ));
    if (r != null && r.$1 > 0) {
      await repo.transfer(widget.account, target, todayJalali(), r.$1, r.$2);
    }
  }

  Future<void> _rename() async {
    var value = name;
    final ok = await _ask(context, 'ویرایش نام حساب',
        TextFormField(initialValue: name, onChanged: (v) => value = v));
    if (!ok || value.trim().isEmpty) return;
    await repo.rename(widget.account.id, value);
    if (mounted) setState(() => name = value.trim());
  }

  Future<void> _showLinkedSettlement(String moveSyncId) async {
    final result =
        await ref.read(settlementProvider).entryForMove(moveSyncId);

    if (!mounted) return;

    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تراکنش تسویه پیدا نشد')),
      );
      return;
    }

    final (entry, person) = result;
    final units = ref.read(unitsProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('تراکنش تسویه مرتبط',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            ListTile(
              dense: true,
              title: const Text('شخص'),
              subtitle: Text(person.name,
                  style: Theme.of(ctx).textTheme.bodyLarge),
            ),
            ListTile(
              dense: true,
              title: const Text('مبلغ'),
              subtitle: Text(
                '${units.format(entry.currency, entry.amount)} (${entry.type.dbValue})',
                style: Theme.of(ctx).textTheme.bodyLarge,
              ),
            ),
            ListTile(
              dense: true,
              title: const Text('تاریخ تراکنش'),
              subtitle: Text(faDigits(entry.date)),
            ),
            ListTile(
              dense: true,
              title: const Text('شرح'),
              subtitle:
                  Text(entry.description.isEmpty ? '—' : entry.description),
            ),
            ListTile(
              dense: true,
              title: const Text('تاریخ تسویه'),
              subtitle: Text(faDigits(entry.settledDate ?? '—')),
            ),
            ListTile(
              dense: true,
              title: const Text('توضیحات تسویه'),
              subtitle:
                  Text(entry.settleNote.isEmpty ? '—' : entry.settleNote),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.person_outline),
              label: const Text('رفتن به حساب شخص'),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AccountScreen(person.id),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final moves =
        ref.watch(bankMovesProvider(widget.account.id)).value ?? const [];
    final linked = ref.watch(settlementMovesProvider).value ?? const {};
    ref.watch(bankAccountsProvider); // keeps the transfer list loaded
    final colors = Theme.of(context).extension<LedgerColors>()!;
    var balance = 0.0, deposits = 0.0, withdrawals = 0.0;
    for (final m in moves) {
      balance += m.amount;
      m.amount > 0 ? deposits += m.amount : withdrawals -= m.amount;
    }

    Widget action(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconButton.filledTonal(
                iconSize: 26, onPressed: onTap, icon: Icon(icon)),
            const SizedBox(height: 4),
            SizedBox(
                height: 20,
                child: FittedBox(
                    fit: BoxFit.scaleDown, child: Text(label, maxLines: 1))),
          ]),
        );

    void showInfo() => showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('خلاصه حساب'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: Icon(Icons.south_west, color: colors.credit),
                  title: const Text('جمع واریزها'),
                  subtitle: Text(units.format(currency, deposits))),
              ListTile(
                  leading: Icon(Icons.north_east, color: colors.debt),
                  title: const Text('جمع برداشت‌ها'),
                  subtitle: Text(units.format(currency, withdrawals))),
            ]),
          ),
        );

    // Balance after each entry, newest first.
    var running = balance;
    final rows = <Widget>[];
    for (final m in moves) {
      final after = running;
      running -= m.amount;
      if (filter != 0 && m.amount.sign != filter) continue;
      final color = m.amount > 0 ? colors.credit : colors.debt;
      final locked = linked.contains(m.syncId);
      rows.add(Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.14),
              child: Icon(m.amount > 0 ? Icons.south_west : Icons.north_east,
                  color: color)),
          title: Text(units.format(currency, m.amount.abs()),
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          subtitle: Text(
              '${faDigits(m.date)}  ${m.description}\nمانده: ${units.format(currency, after)}'),
          trailing: locked
              ? IconButton(
                  icon: const Icon(Icons.link),
                  tooltip: 'مشاهده تراکنش تسویه',
                  onPressed: () => _showLinkedSettlement(m.syncId),
                )
              : PopupMenuButton<bool>(
                  onSelected: (edit) async {
                    if (edit) {
                      await _edit(m);
                    } else if (await _ask(
                        context, 'حذف', const Text('این گردش حذف شود؟'))) {
                      await repo.deleteMove(m.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: true, child: Text('ویرایش')),
                    PopupMenuItem(value: false, child: Text('حذف')),
                  ],
                ),
        ),
      ));
    }

    return GlassScaffold(
      appBar: AppBar(title: Text(name), actions: [
        IconButton(
            tooltip: 'خلاصه حساب',
            icon: const Icon(Icons.info_outline),
            onPressed: showInfo),
        IconButton(
            icon: const Icon(Icons.edit_outlined), onPressed: _rename),
        IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await _ask(context, 'حذف حساب',
                  const Text('این حساب حذف شود؟'))) {
                return;
              }
              await repo.deleteAccount(widget.account.id);
              if (context.mounted) Navigator.pop(context);
            }),
      ]),
      body: PageBody(children: [
        Glass(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Icon(_icons[widget.account.kind], size: 32),
              const SizedBox(height: 8),
              Text(name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              Text(units.format(currency, balance),
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              Row(children: [
                action(Icons.add, 'واریز', () => _move(1)),
                action(Icons.remove, 'برداشت', () => _move(-1)),
                action(Icons.swap_horiz, 'انتقال', _transfer),
                action(Icons.tune, 'تنظیم موجودی', () => _setBalance(balance)),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('همه')),
            ButtonSegment(value: 1, label: Text('واریزها')),
            ButtonSegment(value: -1, label: Text('برداشت‌ها')),
          ],
          selected: {filter},
          onSelectionChanged: (v) => setState(() => filter = v.first),
        ),
        const SizedBox(height: 12),
        ...rows,
      ]),
    );
  }
}