import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/money.dart';
import '../../core/options.dart';
import '../../core/utils/jalali_utils.dart';
import '../../core/utils/text.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../account/settle_sheet.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/amount_field.dart';
import '../shared/glass.dart';
import '../shared/ui.dart';

/// Unpaid installments, oldest first.
final openRentProvider = Provider.autoDispose<List<ReportRow>>((ref) {
  final rows =
      ref.watch(reportProvider((from: null, to: null))).value ??
      const <ReportRow>[];
  return [
    for (final r in rows)
      if (r.entry.rentId != null && !r.entry.done) r
  ]..sort((a, b) => a.entry.date.compareTo(b.entry.date));
});

/// Overdue, or due within the chosen number of days.
final dueRentProvider = Provider.autoDispose<List<ReportRow>>((ref) {
  final days = ref.watch(optionsProvider).remindDays;
  final limit = formatJalali(Jalali.now().addDays(days));
  return [
    for (final r in ref.watch(openRentProvider))
      if (r.entry.date.compareTo(limit) <= 0) r
  ];
});

Future<void> addRent(BuildContext context, WidgetRef ref,
    {int? personId}) async {
  final profile = ref.read(activeProfileProvider);
  if (profile == null) return;
  final people = await ref
      .read(personRepositoryProvider)
      .watch(profile.id)
      .first;
  if (!context.mounted) return;
  if (people.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ابتدا یک شخص اضافه کنید')));
    return;
  }
  var person = personId ?? people.first.id;
  var amount = '', count = '12', title = 'اجاره';
  var first = todayJalali();
  var type = TxType.debt;
  final units = ref.read(unitsProvider);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (_, setState) => AlertDialog(
        scrollable: true,
        title: const Text('قرارداد اجاره'),
        content: Column(children: [
          DropdownButtonFormField<int>(
              initialValue: person,
              decoration: const InputDecoration(labelText: 'مستأجر'),
              items: [
                for (final p in people)
                  DropdownMenuItem(value: p.id, child: Text(p.name))
              ],
              onChanged: (v) => person = v!),
          const SizedBox(height: 12),
          TextFormField(
              initialValue: title,
              decoration: const InputDecoration(labelText: 'عنوان'),
              onChanged: (v) => title = v),
          const SizedBox(height: 12),
          SegmentedButton<TxType>(
              segments: [
                for (final t in TxType.values)
                  ButtonSegment(value: t, label: Text(t.dbValue)),
              ],
              selected: {type},
              onSelectionChanged: (v) => setState(() => type = v.first)),
          const SizedBox(height: 12),
          AmountField(
              unit: units.name(Currency.toman), onChanged: (v) => amount = v),
          const SizedBox(height: 12),
          TextFormField(
              initialValue: count,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'تعداد ماه'),
              onChanged: (v) => count = v),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text('اولین سررسید: ${faDigits(first)}'),
              onPressed: () async {
                final d = await showPersianDatePicker(
                    context: c,
                    initialDate: tryParseJalali(first)!,
                    firstDate: Jalali(1350),
                    lastDate: Jalali(1450, 12, 29));
                if (d != null) setState(() => first = formatJalali(d));
              }),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('ثبت')),
        ],
      ),
    ),
  );
  final value = units.stored(Currency.toman, parseAmount(amount));
  final months = int.tryParse(toLatinDigits(count)) ?? 0;
  if (ok != true || value <= 0 || months < 1 || months > 120) return;

  final start = tryParseJalali(first)!;
  final rentId = const Uuid().v4();
  for (var i = 0; i < months; i++) {
    final m = start.month - 1 + i;
    final year = start.year + m ~/ 12, month = m % 12 + 1;
    final length = Jalali(year, month).monthLength;
    final day = start.day > length ? length : start.day;
    await ref.read(ledgerRepositoryProvider).save(LedgerEntry(
        personId: person,
        date: formatJalali(Jalali(year, month, day)),
        type: type,
        amount: value,
        currency: Currency.toman,
        description: '$title ${i + 1}/$months',
        rentId: rentId));
  }
}

class RentScreen extends ConsumerWidget {
  const RentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openRentProvider);
    final today = todayJalali();
    final late = open.where((r) => r.entry.date.compareTo(today) < 0).toList();
    final next = open.where((r) => r.entry.date.compareTo(today) >= 0).toList();

    List<Widget> section(String title, List<ReportRow> rows) => [
          if (rows.isNotEmpty) ...[
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('$title (${money(rows.length)})',
                    style: Theme.of(context).textTheme.titleMedium)),
            for (final (:entry, :person) in rows) ...[
              EntryCard(
                  title: person.name,
                  entry: entry,
                  onTap: () => context.go('/people/${person.id}')),
              Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                      icon: const Icon(Icons.check),
                      label: Text(entry.type == TxType.debt
                          ? 'دریافت شد'
                          : 'پرداخت شد'),
                      onPressed: () => showSettle(context, [entry]))),
            ],
          ],
        ];

    return GlassScaffold(
      appBar: AppBar(title: const Text('مدیریت اجاره')),
      floatingActionButton: FloatingActionButton.extended(
          heroTag: 'addRent',
          onPressed: () => addRent(context, ref),
          icon: const Icon(Icons.add_home_work_outlined),
          label: const Text('قرارداد جدید')),
      body: PageBody(children: [
        if (open.isEmpty)
          const EmptyState(Icons.home_work_outlined, 'اجاره بازی وجود ندارد'),
        ...section('معوق', late),
        ...section('پیش رو', next),
      ]),
    );
  }
}

/// Pops up once per app run when rent is due.
class RentReminder extends ConsumerStatefulWidget {
  const RentReminder({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<RentReminder> createState() => _RentReminderState();
}

class _RentReminderState extends ConsumerState<RentReminder> {
  bool shown = false;

  @override
  Widget build(BuildContext context) {
    final due = ref.watch(dueRentProvider);
    final options = ref.watch(optionsProvider);
    if (!shown && options.popup && due.isNotEmpty) {
      shown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final units = ref.read(unitsProvider);
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            icon: const Icon(Icons.notification_important, size: 40),
            title: const Text('یادآوری اجاره'),
            scrollable: true,
            content: Column(children: [
              for (final (:entry, :person) in due)
                ListTile(
                    title: Text(person.name),
                    subtitle: Text(faDigits(entry.date)),
                    trailing:
                        Text(units.format(entry.currency, entry.amount))),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('متوجه شدم')),
              FilledButton(
                  onPressed: () {
                    Navigator.pop(c);
                    context.go('/rent');
                  },
                  child: const Text('مشاهده')),
            ],
          ),
        );
      });
    }
    return widget.child;
  }
}
