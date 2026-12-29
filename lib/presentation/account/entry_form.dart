import 'package:flutter/material.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import '../../core/utils/jalali_utils.dart';
import '../../core/money.dart';
import '../../core/prefs.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../providers/providers.dart';
import '../shared/amount_field.dart';
import '../shared/ui.dart';

class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({super.key, required this.personId, this.entry});
  final int personId;
  final LedgerEntry? entry;
  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm> {
  late var type = widget.entry?.type ?? TxType.debt;
  late var currency = widget.entry?.currency ?? ref.read(prefsProvider).currency;
  late var date = widget.entry?.date ?? todayJalali();
  late var amount = widget.entry == null
      ? ''
      : '${ref.read(unitsProvider).shown(widget.entry!.currency, widget.entry!.amount)}';
  late var description = widget.entry?.description ?? '';

  Future<void> _pickDate() async {
    final picked = await showPersianDatePicker(
      context: context,
      initialDate: tryParseJalali(date) ?? Jalali.now(),
      firstDate: Jalali(1350),
      lastDate: Jalali(1450, 12, 29),
    );
    if (picked != null) setState(() => date = formatJalali(picked));
  }

  Future<void> _save() async {
    try {
      await ref.read(ledgerRepositoryProvider).save(LedgerEntry(
          id: widget.entry?.id ?? 0,
          personId: widget.personId,
          date: date,
          type: type,
          amount: ref
              .read(unitsProvider)
              .stored(currency, parseAmount(amount)),
          currency: currency,
          description: description,
          done: widget.entry?.done ?? false));
      if (mounted) Navigator.pop(context);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<LedgerColors>()!;
    final units = ref.watch(unitsProvider);
    Color colorOf(TxType t) => t == TxType.debt ? colors.debt : colors.credit;

    Widget choice(TxType t, IconData icon) {
      final selected = type == t;
      final color = colorOf(t);
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => type = t),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: selected ? color : Theme.of(context).dividerColor,
                  width: selected ? 2 : 1),
            ),
            child: Column(children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              Text(t.dbValue,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
      );
    }

    return GlassScaffold(
      appBar: AppBar(
          title: Text(widget.entry == null ? 'تراکنش جدید' : 'ویرایش تراکنش')),
      body: PageBody(children: [
        Row(children: [
          choice(TxType.debt, Icons.north_east),
          const SizedBox(width: 12),
          choice(TxType.credit, Icons.south_west),
        ]),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          for (final c in Currency.values)
            ChoiceChip(
                label: Text(units.name(c)),
                selected: currency == c,
                onSelected: (_) => setState(() => currency = c)),
        ]),
        const SizedBox(height: 16),
        AmountField(
            unit: units.name(currency),
            initial: widget.entry == null
                ? null
                : units.shown(widget.entry!.currency, widget.entry!.amount),
            onChanged: (v) => amount = v),
        const SizedBox(height: 16),
        ActionChip(
            avatar: const Icon(Icons.calendar_month, size: 18),
            label: Text(faDigits(date)),
            onPressed: _pickDate),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: description,
          decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)'),
          onChanged: (v) => description = v,
        ),
        const SizedBox(height: 24),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: colorOf(type),
                foregroundColor: Theme.of(context).colorScheme.surface,
                minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            child: Text('ثبت ${type.dbValue}')),
      ]),
    );
  }
}
