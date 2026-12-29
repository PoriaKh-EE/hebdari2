import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import '../../core/money.dart';
import '../../core/utils/jalali_utils.dart';
import '../../data/db/database_provider.dart';
import '../../data/repositories/bank_repository.dart';
import '../../data/repositories/settlement_repository.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../bank/bank_screen.dart';
import '../shared/ui.dart';

final settlementProvider =
    Provider((ref) => SettlementRepository(ref.watch(databaseProvider)));

void _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(child: child)));

void showSettle(BuildContext context, List<LedgerEntry> entries) =>
    _sheet(context, _Settle(entries));
void showSettlement(BuildContext context, LedgerEntry entry) =>
    _sheet(context, _Details(entry));

class _Settle extends ConsumerStatefulWidget {
  const _Settle(this.entries);
  final List<LedgerEntry> entries;
  @override
  ConsumerState<_Settle> createState() => _SettleState();
}

class _SettleState extends ConsumerState<_Settle> {
  var date = todayJalali();
  var note = '';
  int? accountId;
  bool? direction; // null = debt deposits, credit withdraws
  var busy = false;

  bool _deposit(LedgerEntry e) => direction ?? e.type == TxType.credit;

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final entries = widget.entries;
    final single = entries.length == 1;
    final currencies = {for (final e in entries) e.currency};
    final accounts = [
      for (final (a, _) in ref.watch(bankAccountsProvider).value ??
              const <AccountBalance>[])
        if (currencies.length == 1 && a.kind.currency == currencies.first) a
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          single
              ? 'تسویه ${units.format(entries.first.currency, entries.first.amount)}'
              : 'تسویه ${money(entries.length)} مورد',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 16),
      OutlinedButton.icon(
          icon: const Icon(Icons.calendar_month),
          label: Text('تاریخ تسویه: ${faDigits(date)}'),
          onPressed: () async {
            final picked = await showPersianDatePicker(
                context: context,
                initialDate: tryParseJalali(date)!,
                firstDate: Jalali(1350),
                lastDate: Jalali(1450, 12, 29));
            if (picked != null) setState(() => date = formatJalali(picked));
          }),
      const SizedBox(height: 12),
      TextField(
          maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'توضیحات تسویه (روش پرداخت، شماره پیگیری…)'),
          onChanged: (v) => note = v),
      const SizedBox(height: 12),
      DropdownButtonFormField<int?>(
        initialValue: accountId,
        decoration: const InputDecoration(labelText: 'ثبت در حساب بانکی'),
        items: [
          const DropdownMenuItem(value: null, child: Text('ثبت نشود')),
          for (final a in accounts)
            DropdownMenuItem(value: a.id, child: Text(a.name)),
        ],
        onChanged: (v) => setState(() => accountId = v),
      ),
      if (accountId != null && single) ...[
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('واریز')),
            ButtonSegment(value: false, label: Text('برداشت')),
          ],
          selected: {_deposit(entries.first)},
          onSelectionChanged: (v) => setState(() => direction = v.first),
        ),
      ],
      if (accountId != null && !single)
        const Text('بدهی‌ها برداشت و بستانکاری‌ها واریز می‌شوند.'),
      const SizedBox(height: 20),
      FilledButton(
          onPressed: busy
              ? null
              : () async {
                  setState(() => busy = true);
                  await ref.read(settlementProvider).settle(entries,
                      date: date,
                      note: note.trim(),
                      accountId: accountId,
                      deposit: _deposit);
                  if (context.mounted) Navigator.pop(context);
                },
          child: const Text('ثبت تسویه')),
    ]);
  }
}

class _Details extends ConsumerWidget {
  const _Details(this.entry);
  final LedgerEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final repo = ref.read(settlementProvider);
    Widget row(String label, String value) => ListTile(
        dense: true,
        title: Text(label),
        subtitle: Text(value.isEmpty ? '—' : value,
            style: Theme.of(context).textTheme.bodyLarge));

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('جزئیات تسویه', style: Theme.of(context).textTheme.titleLarge),
      row('مبلغ',
          '${units.format(entry.currency, entry.amount)} (${entry.type.dbValue})'),
      row('تاریخ تراکنش', faDigits(entry.date)),
      row('شرح تراکنش', entry.description),
      row('تاریخ تسویه', faDigits(entry.settledDate ?? 'ثبت نشده')),
      row('توضیحات تسویه', entry.settleNote),
      if (entry.settleMove case final id?)
        FutureBuilder(
          future: repo.bankRecord(id),
          builder: (_, s) => row(
              'حساب بانکی',
              switch (s.data) {
                (final move, final account) =>
                  '${move.amount > 0 ? 'واریز به' : 'برداشت از'} ${account.name}',
                null => 'رکورد بانکی موجود نیست',
              }),
        )
      else
        row('حساب بانکی', 'ثبت نشده'),
      OutlinedButton.icon(
          icon: const Icon(Icons.undo),
          label: Text(entry.settleMove == null
              ? 'برگشت به باز'
              : 'برگشت به باز و حذف رکورد بانکی'),
          onPressed: () async {
            await repo.reopen(entry);
            if (context.mounted) Navigator.pop(context);
          }),
    ]);
  }
}
