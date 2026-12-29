import '../../core/money.dart';
import '../../domain/enums.dart';
import '../shared/entry_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/models.dart';
import '../persons/people_screen.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/ui.dart';
import '../rent/rent_screen.dart';
import 'entry_form.dart';
import 'settle_sheet.dart';

Future<bool> _confirm(BuildContext context, String message,
        [String action = 'حذف']) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(message), actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ]),
    ) ??
    false;

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen(this.personId, {super.key});
  final int personId;
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  int status = 0;
  ListSetup setup = defaultSetup;
  Currency? currency; // null = all

  @override
  Widget build(BuildContext context) {
    final personId = widget.personId;
    final person = (ref.watch(personsProvider('')).value ?? const <Person>[])
        .where((p) => p.id == personId)
        .firstOrNull;
    if (person == null) {
      return GlassScaffold(
          appBar: AppBar(),
          body: const EmptyState(Icons.person_off, 'شخص پیدا نشد'));
    }
    final entries = ref.watch(personEntriesProvider(personId)).value ??
        const <LedgerEntry>[];
    final totals = ref
            .watch(totalsProvider((personId: personId, from: null, to: null)))
            .value ??
        const {};
    final repo = ref.read(ledgerRepositoryProvider);
    final due = [
      for (final e in entries)
        if (!e.done &&
            !e.upcoming &&
            (currency == null || e.currency == currency))
          e
    ];
    final rows = <ReportRow>[
      for (final e in entries)
        if (hasStatus(e, status) &&
            (currency == null || e.currency == currency))
          (entry: e, person: person)
    ];
    void openForm([LedgerEntry? entry]) =>
        Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => EntryForm(personId: personId, entry: entry)));

    return GlassScaffold(
      appBar: AppBar(title: Text(person.name), actions: [
        IconButton(
            tooltip: 'اجاره جدید',
            icon: const Icon(Icons.add_home_work_outlined),
            onPressed: () => addRent(context, ref, personId: personId)),
        if (person.phone.isNotEmpty)
          IconButton(
              tooltip: 'کپی شماره تلفن',
              icon: const Icon(Icons.phone_outlined),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: person.phone));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('شماره کپی شد')));
              }),
        IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => editPerson(context, ref,
                profileId: person.profileId, person: person)),
        IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await _confirm(context, 'شخص و همه تراکنش‌ها حذف شود؟')) {
                return;
              }
              await ref.read(personRepositoryProvider).delete(personId);
              if (context.mounted) context.go('/people');
            }),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          heroTag: 'addEntry',
          onPressed: openForm,
          icon: const Icon(Icons.add),
          label: const Text('تراکنش جدید')),
      body: PageBody(children: [
        Wrap(spacing: 8, children: [
          for (final c in <Currency?>[null, ...Currency.values])
            ChoiceChip(
                label: Text(c == null
                    ? 'همه ارزها'
                    : ref.watch(unitsProvider).name(c)),
                selected: currency == c,
                onSelected: (_) => setState(() => currency = c)),
        ]),
        const SizedBox(height: 12),
        SummaryGrid({
          for (final MapEntry(:key, :value) in totals.cast<Currency, Balance>().entries)
            if (currency == null || key == currency) key: value
        }),
        const SizedBox(height: 12),
        FilterBar(
            status: status,
            setup: setup,
            onStatus: (v) => setState(() => status = v),
            onSetup: (v) => setState(() => setup = v)),
        if (status < 2 && due.length > 1)
          TextButton.icon(
              icon: const Icon(Icons.done_all),
              label: const Text('تسویه همه'),
              onPressed: () => showSettle(context, due)),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const EmptyState(Icons.receipt_long, 'موردی نیست'),
        ...arrange(context, rows, setup, (r) {
          final e = r.entry;
          return EntryCard(
            title: e.description.isEmpty ? e.type.dbValue : e.description,
            entry: e,
            onTap: () => e.done ? showSettlement(context, e) : openForm(e),
            action: e.done
                ? null
                : IconButton.filledTonal(
                    tooltip: 'تسویه',
                    icon: const Icon(Icons.check),
                    onPressed: () => showSettle(context, [e])),
            menu: PopupMenuButton<bool>(
              onSelected: (open) async {
                if (open) {
                  e.done ? showSettlement(context, e) : openForm(e);
                } else if (await _confirm(context, 'تراکنش حذف شود؟')) {
                  await ref.read(settlementProvider).reopen(e);
                  await repo.delete(e.id);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: true,
                    child: Text(e.done ? 'جزئیات تسویه' : 'ویرایش')),
                const PopupMenuItem(value: false, child: Text('حذف')),
              ],
            ),
          );
        }),
      ]),
    );
  }
}
