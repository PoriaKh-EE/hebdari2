import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/money.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';

String faDigits(String s) => s.replaceAllMapped(
    RegExp('[0-9]'), (m) => String.fromCharCode(0x06F0 + int.parse(m[0]!)));

String money(num value) => NumberFormat.decimalPattern('fa').format(value);

/// Centered column, so wide windows don't stretch the content.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              children: children),
        ),
      );
}

/// One card per currency, two per row when there is room.
class SummaryGrid extends StatelessWidget {
  const SummaryGrid(this.totals, {super.key});
  final Map<Currency, Balance> totals;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final two = c.maxWidth >= 640 && totals.length > 1;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final MapEntry(:key, :value) in totals.entries)
            SizedBox(
                width: two ? (c.maxWidth - 12) / 2 : c.maxWidth,
                child: _SummaryCard(key, value)),
        ]);
      });
}

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard(this.currency, this.balance);
  final Currency currency;
  final Balance balance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final colors = Theme.of(context).extension<LedgerColors>()!;
    final text = Theme.of(context).textTheme;
    final net = balance.credit - balance.debt;
    final netColor = net < 0 ? colors.debt : colors.credit;

    Widget legend(String label, double value, Color color) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            CircleAvatar(radius: 5, backgroundColor: color),
            const SizedBox(width: 8),
            Text(label, style: text.bodyMedium),
            const Spacer(),
            Text(units.amount(currency, value),
                style: text.titleMedium?.copyWith(color: color)),
          ]),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          SizedBox.square(
            dimension: 96,
            child: PieChart(PieChartData(
              centerSpaceRadius: 34,
              sectionsSpace: 3,
              startDegreeOffset: -90,
              sections: [
                for (final (value, color) in [
                  (balance.debt, colors.debt),
                  (balance.credit, colors.credit),
                ])
                  if (value > 0)
                    PieChartSectionData(
                        value: value,
                        color: color,
                        radius: 12,
                        showTitle: false),
              ],
            )),
          ),
          const SizedBox(width: 24),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(
                    switch (currency) {
                      Currency.toman => Icons.payments_outlined,
                      Currency.dollar => Icons.attach_money,
                      Currency.gold => Icons.diamond_outlined,
                    },
                    size: 18),
                const SizedBox(width: 6),
                Text('خالص ${units.name(currency)}', style: text.labelLarge),
              ]),
              Text('${units.amount(currency, net.abs())} ${net < 0 ? 'بدهی' : 'بستانکاری'}',
                  style: text.headlineSmall?.copyWith(
                      color: netColor, fontWeight: FontWeight.bold)),
              legend('بدهی', balance.debt, colors.debt),
              legend('بستانکاری', balance.credit, colors.credit),
            ]),
          ),
        ]),
      ),
    );
  }
}

class EntryCard extends ConsumerWidget {
  const EntryCard(
      {super.key,
      required this.title,
      required this.entry,
      this.onTap,
      this.menu,
      this.due = false,
      this.overdue = false});
  final VoidCallback? onTap;
  final Widget? menu;
  final String title;
  final LedgerEntry entry;
  final bool due;
  final bool overdue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final colors = Theme.of(context).extension<LedgerColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final debt = entry.type == TxType.debt;
    final color = debt ? colors.debt : colors.credit;
    final highlight = overdue
        ? scheme.errorContainer
        : due
            ? scheme.tertiaryContainer
            : null;
    final borderColor = overdue
        ? scheme.error
        : due
            ? scheme.tertiary
            : null;
    final badge = overdue
        ? 'معوق'
        : due
            ? 'سررسید'
            : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: highlight,
      shape: borderColor == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderColor, width: 1.2),
            ),
      child: ListTile(
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(debt ? Icons.north_east : Icons.south_west, color: color),
        ),
        title: Row(
          children: [
            Expanded(child: Text(title)),
            if (badge != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (overdue ? scheme.error : scheme.tertiary)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: overdue ? scheme.error : scheme.tertiary,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text([
          faDigits(entry.date),
          if (entry.description.isNotEmpty) entry.description,
          if (entry.done)
            'تسویه‌شده ${faDigits(entry.settledDate ?? '')}',
        ].join('  •  ')),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(units.format(entry.currency, entry.amount),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                  decoration:
                      entry.done ? TextDecoration.lineThrough : null)),
          ?menu,
        ]),
      ),
    );
  }
}
