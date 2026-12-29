import 'package:flutter/material.dart';
import '../../core/utils/jalali_utils.dart';
import '../../domain/models.dart';
import 'ui.dart';

const statuses = ['باز', 'معوق', 'تسویه‌شده', 'همه'];
const _months = ['فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', 'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'];

bool hasStatus(LedgerEntry e, int status) => switch (status) {
      0 => !e.done,
      1 => !e.done && e.date.compareTo(todayJalali()) < 0,
      2 => e.done,
      _ => true,
    };

enum SortBy { date, amount, name }

enum GroupBy { none, month, person, currency }

typedef ListSetup = ({SortBy sort, GroupBy group, bool desc});

const ListSetup defaultSetup =
    (sort: SortBy.date, group: GroupBy.none, desc: false);

/// One row: status chips, then a single sort and group menu.
class FilterBar extends StatelessWidget {
  const FilterBar(
      {super.key,
      required this.status,
      required this.setup,
      required this.onStatus,
      required this.onSetup});
  final int status;
  final ListSetup setup;
  final ValueChanged<int> onStatus;
  final ValueChanged<ListSetup> onSetup;

  @override
  Widget build(BuildContext context) {
    PopupMenuEntry<VoidCallback> item(String label, bool on, ListSetup next) =>
        CheckedPopupMenuItem(
            value: () => onSetup(next), checked: on, child: Text(label));
    final (:sort, :group, :desc) = setup;
    return Row(children: [
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, label) in statuses.indexed)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                    label: Text(label),
                    selected: status == i,
                    onSelected: (_) => onStatus(i)),
              ),
          ]),
        ),
      ),
      PopupMenuButton<VoidCallback>(
        icon: const Icon(Icons.sort),
        tooltip: 'مرتب‌سازی و گروه‌بندی',
        onSelected: (apply) => apply(),
        itemBuilder: (_) => [
          for (final (s, label) in [
            (SortBy.date, 'بر اساس سررسید'),
            (SortBy.amount, 'بر اساس مبلغ'),
            (SortBy.name, 'بر اساس نام'),
          ])
            item(label, sort == s, (sort: s, group: group, desc: desc)),
          item('نزولی', desc, (sort: sort, group: group, desc: !desc)),
          const PopupMenuDivider(),
          for (final (g, label) in [
            (GroupBy.none, 'بدون گروه'),
            (GroupBy.month, 'گروه: ماه'),
            (GroupBy.person, 'گروه: شخص'),
            (GroupBy.currency, 'گروه: ارز'),
          ])
            item(label, group == g, (sort: sort, group: g, desc: desc)),
        ],
      ),
    ]);
  }
}

List<Widget> arrange(BuildContext context, List<ReportRow> rows,
    ListSetup setup, Widget Function(ReportRow) tile) {
  final sorted = [...rows]..sort((a, b) {
      final result = switch (setup.sort) {
        SortBy.date => a.entry.date.compareTo(b.entry.date),
        SortBy.amount => a.entry.amount.compareTo(b.entry.amount),
        SortBy.name => a.person.name.compareTo(b.person.name),
      };
      return setup.desc ? -result : result;
    });
  if (setup.group == GroupBy.none) return [for (final r in sorted) tile(r)];

  final groups = <String, List<ReportRow>>{};
  for (final r in sorted) {
    final date = r.entry.date;
    final key = switch (setup.group) {
      GroupBy.month =>
        '${_months[int.parse(date.substring(5, 7)) - 1]} ${faDigits(date.substring(0, 4))}',
      GroupBy.person => r.person.name,
      _ => r.entry.currency.dbValue,
    };
    (groups[key] ??= []).add(r);
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries) ...[
      Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text('$key (${money(value.length)})',
              style: Theme.of(context).textTheme.titleMedium)),
      for (final r in value) tile(r),
    ],
  ];
}
