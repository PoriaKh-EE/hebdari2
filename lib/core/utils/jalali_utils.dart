import 'package:shamsi_date/shamsi_date.dart';
import 'text.dart';

/// Dates are stored as zero-padded YYYY/MM/DD, so string order = date order.
String formatJalali(Jalali d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

String todayJalali() => formatJalali(Jalali.now());

/// Returns null for badly formed or impossible dates.
Jalali? tryParseJalali(String input) {
  final m = RegExp(r'^(\d{4})/(\d{1,2})/(\d{1,2})$')
      .firstMatch(toLatinDigits(input.trim()));
  if (m == null) return null;
  try {
    return Jalali(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  } catch (_) {
    return null;
  }
}
