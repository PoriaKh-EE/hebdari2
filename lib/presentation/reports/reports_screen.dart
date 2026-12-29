import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import '../../core/money.dart';
import '../../core/utils/jalali_utils.dart';
import '../../data/export/exporter.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../account/settle_sheet.dart';
import '../providers/providers.dart';
import '../shared/adaptive_shell.dart';
import '../shared/ui.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? from, to;
  bool? settled = false; // false = open, true = settled, null = both

  Future<void> _pick({required bool isFrom}) async {
    final picked = await showPersianDatePicker(
      context: context,
      initialDate: tryParseJalali((isFrom ? from : to) ?? '') ?? Jalali.now(),
      firstDate: Jalali(1350),
      lastDate: Jalali(1450, 12, 29),
    );
    if (picked == null) return;
    final value = formatJalali(picked);
    setState(() {
      if (isFrom) {
        from = value;
        if (to != null && to!.compareTo(value) < 0) to = null;
      } else {
        to = value;
        if (from != null && from!.compareTo(value) > 0) from = null;
      }
    });
  }

  Future<void> _export(String type, List<ReportRow> rows) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await FilePicker.saveFile(
        fileName: 'hesabdari-${todayJalali().replaceAll('/', '-')}.$type',
        bytes: type == 'csv' ? buildCsv(rows, ref.read(unitsProvider))
            : buildXlsx(rows, ref.read(unitsProvider)),
      );
      if (saved != null) {
        messenger.showSnackBar(const SnackBar(content: Text('فایل ذخیره شد')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('خطا در ذخیره: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(reportProvider((from: from, to: to))).value ??
        const <ReportRow>[];
    // The same rows drive the totals, the list and the export.
    final rows = [
      for (final r in all)
        if (settled == null || r.entry.done == settled) r
    ];
    final totals = <Currency, Balance>{};
    for (final (:entry, person: _) in rows) {
      if (entry.upcoming) continue;
      final old = totals[entry.currency] ?? (debt: 0.0, credit: 0.0);
      totals[entry.currency] = entry.type == TxType.debt
          ? (debt: old.debt + entry.amount, credit: old.credit)
          : (debt: old.debt, credit: old.credit + entry.amount);
    }

    return GlassScaffold(
      appBar: AppBar(title: const Text('گزارش‌ها'), actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.file_download_outlined),
          tooltip: 'خروجی',
          enabled: rows.isNotEmpty,
          onSelected: (type) => _export(type, rows),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'xlsx', child: Text('خروجی Excel')),
            PopupMenuItem(value: 'csv', child: Text('خروجی CSV')),
          ],
        ),
      ]),
      body: PageBody(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          ActionChip(
              avatar: const Icon(Icons.calendar_today, size: 18),
              label: Text('از ${faDigits(from ?? 'ابتدا')}'),
              onPressed: () => _pick(isFrom: true)),
          ActionChip(
              avatar: const Icon(Icons.event, size: 18),
              label: Text('تا ${faDigits(to ?? 'انتها')}'),
              onPressed: () => _pick(isFrom: false)),
          ActionChip(
              label: const Text('این ماه'),
              onPressed: () {
                final now = Jalali.now();
                setState(() {
                  from = formatJalali(Jalali(now.year, now.month, 1));
                  to = formatJalali(now);
                });
              }),
          ActionChip(
              label: const Text('همه'),
              onPressed: () => setState(() => from = to = null)),
        ]),
        const SizedBox(height: 16),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('باز')),
            ButtonSegment(value: 1, label: Text('تسویه‌شده')),
            ButtonSegment(value: 2, label: Text('همه')),
          ],
          selected: {
            switch (settled) { false => 0, true => 1, null => 2 }
          },
          onSelectionChanged: (v) =>
              setState(() => settled = v.first == 2 ? null : v.first == 1),
        ),
        const SizedBox(height: 16),
        SummaryGrid(totals),
        const SizedBox(height: 24),
        if (rows.isEmpty)
          const EmptyState(Icons.bar_chart, 'تراکنشی در این بازه نیست')
        else ...[
          Text('تراکنش‌ها', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final (:entry, :person) in rows)
            EntryCard(
                title: person.name,
                entry: entry,
                onTap: entry.done
                    ? () => showSettlement(context, entry)
                    : null),
        ],
      ]),
    );
  }
}
