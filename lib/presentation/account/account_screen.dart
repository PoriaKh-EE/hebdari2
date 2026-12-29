import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/jalali_utils.dart';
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

const _monthNames = [
  '',
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند',
];

/// Group key YYYY/MM and a Persian label like «دی ۱۴۰۴».
(String key, String label) _monthMeta(String date) {
  final parts = date.split('/');
  if (parts.length < 2) return (date, faDigits(date));
  final y = parts[0];
  final m = int.tryParse(parts[1]) ?? 0;
  final name = (m >= 1 && m <= 12) ? _monthNames[m] : parts[1];
  return ('$y/${parts[1].padLeft(2, '0')}', '${faDigits(name)} ${faDigits(y)}');
}

/// Due / overdue: open entry whose date is today or earlier (not future rent).
bool _isDue(LedgerEntry e) =>
    !e.done && !e.upcoming && e.date.compareTo(todayJalali()) <= 0;

bool _isOverdue(LedgerEntry e) =>
    !e.done && !e.upcoming && e.date.compareTo(todayJalali()) < 0;

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen(this.personId, {super.key});
  final int personId;
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool showDone = false;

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
    final open = entries.where((e) => !e.done).toList();
    final shown = showDone ? entries.where((e) => e.done).toList() : open;
    void openForm([LedgerEntry? entry]) =>
        Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => EntryForm(personId: personId, entry: entry)));

    // Newest months first; within month keep list order (usually newest first).
    final grouped = <String, List<LedgerEntry>>{};
    final labels = <String, String>{};
    for (final e in shown) {
      final (key, label) = _monthMeta(e.date);
      (grouped[key] ??= []).add(e);
      labels[key] = label;
    }
    final monthKeys = grouped.keys.toList()
      ..sort((a, b) => b.compareTo(a));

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
        SummaryGrid(totals.cast()),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(
                value: false, label: Text('باز (${money(open.length)})')),
            ButtonSegment(
                value: true,
                label: Text(
                    'تسویه‌شده (${money(entries.length - open.length)})')),
          ],
          selected: {showDone},
          onSelectionChanged: (v) => setState(() => showDone = v.first),
        ),
        const SizedBox(height: 12),
        if (!showDone && open.where((e) => !e.upcoming).length > 1)
          OutlinedButton.icon(
              icon: const Icon(Icons.done_all),
              label: const Text('تسویه همه'),
              onPressed: () => showSettle(
                  context, open.where((e) => !e.upcoming).toList())),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          EmptyState(Icons.check_circle_outline,
              showDone ? 'هنوز چیزی تسویه نشده' : 'حساب باز ندارد'),
        for (final key in monthKeys) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Row(
              children: [
                Icon(Icons.calendar_month_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  labels[key]!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${faDigits('${grouped[key]!.length}')})',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          for (final e in grouped[key]!) ...[
            EntryCard(
              title: e.type.dbValue,
              entry: e,
              due: _isDue(e),
              overdue: _isOverdue(e),
              onTap: () => e.done ? showSettlement(context, e) : openForm(e),
              menu: IconButton(
                  tooltip: 'حذف',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await _confirm(context, 'تراکنش حذف شود؟')) {
                      await ref.read(settlementProvider).reopen(e);
                      await repo.delete(e.id);
                    }
                  }),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                  icon: Icon(e.done ? Icons.info_outline : Icons.check),
                  label: Text(e.done ? 'جزئیات تسویه' : 'تسویه'),
                  onPressed: () => e.done
                      ? showSettlement(context, e)
                      : showSettle(context, [e])),
            ),
          ],
        ],
      ]),
    );
  }
}
