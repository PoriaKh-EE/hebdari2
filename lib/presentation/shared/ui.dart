import 'package:fl_chart/fl_chart.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import '../../core/utils/jalali_utils.dart';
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
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 88 + MediaQuery.paddingOf(context).bottom),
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

    Widget legend(String label, double value, Color color) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            CircleAvatar(radius: 5, backgroundColor: color),
            const SizedBox(width: 6),
            Text(label, style: text.bodyMedium),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(units.amount(currency, value),
                      maxLines: 1,
                      style: text.titleMedium?.copyWith(color: color))),
            ),
          ]),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          SizedBox.square(
            dimension: 88,
            child: PieChart(PieChartData(
              centerSpaceRadius: 30,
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
          const SizedBox(width: 16),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('خالص ${units.name(currency)}', style: text.labelLarge),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      '${units.amount(currency, net.abs())} ${net < 0 ? 'بدهی' : 'بستانکاری'}',
                      maxLines: 1,
                      style: text.headlineSmall?.copyWith(
                          color: netColor, fontWeight: FontWeight.bold))),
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
      this.action});
  final String title;
  final LedgerEntry entry;
  final VoidCallback? onTap;
  final Widget? menu, action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final colors = Theme.of(context).extension<LedgerColors>()!;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = entry.type == TxType.debt ? colors.debt : colors.credit;
    final due = tryParseJalali(entry.date);
    final days =
        due == null ? 0 : due.julianDayNumber - Jalali.now().julianDayNumber;
    final late = !entry.done && days < 0;
    final status = entry.done
        ? 'تسویه ${faDigits(entry.settledDate ?? '')}'
        : late
            ? '${money(-days)} روز معوق'
            : days == 0
                ? 'سررسید امروز'
                : '${money(days)} روز مانده';

    final described = entry.description.isNotEmpty;
    // In RTL the last children of the row sit on the left.
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
              border: BorderDirectional(
                  start: BorderSide(color: color, width: 4))),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall),
                    const SizedBox(height: 4),
                    Text(status,
                        style: text.bodySmall?.copyWith(
                            color: late ? scheme.error : null,
                            fontWeight: late ? FontWeight.bold : null)),
                    Text(
                        [
                          faDigits(entry.date),
                          if (described && title != entry.description)
                            entry.description,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall),
                  ]),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                        TextSpan(
                            text: units.amount(entry.currency, entry.amount),
                            children: [
                              TextSpan(
                                  text: ' ${units.name(entry.currency)}',
                                  style: text.labelMedium
                                      ?.copyWith(color: color)),
                            ]),
                        maxLines: 1,
                        style: text.titleLarge?.copyWith(
                            color: color, fontWeight: FontWeight.bold))),
                Text(entry.type.dbValue,
                    style: text.labelSmall?.copyWith(color: color)),
              ]),
            ),
            if (action != null || menu != null) ...[
              const SizedBox(width: 4),
              Column(mainAxisSize: MainAxisSize.min, children: [?action, ?menu]),
            ],
          ]),
        ),
      ),
    );
  }
}
