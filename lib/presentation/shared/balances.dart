import '../../domain/enums.dart';
import '../../domain/models.dart';

/// Open net per person and currency (positive = بستانکاری).
Map<int, Map<Currency, double>> openNets(List<ReportRow> rows) {
  final result = <int, Map<Currency, double>>{};
  for (final (:entry, :person) in rows) {
    if (entry.done || entry.upcoming) continue;
    final nets = result.putIfAbsent(person.id, () => {});
    final signed = entry.type == TxType.credit ? entry.amount : -entry.amount;
    nets[entry.currency] = (nets[entry.currency] ?? 0) + signed;
  }
  return result;
}
