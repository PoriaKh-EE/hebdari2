import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../../core/money.dart';
import '../../domain/models.dart';

const _headers = ['تاریخ سررسید', 'نام', 'نوع', 'مبلغ', 'ارز', 'توضیحات', 'تسویه', 'تاریخ تسویه', 'توضیح تسویه'];

List<Object> _cells(ReportRow r, Units units) => [
      r.entry.date,
      r.person.name,
      r.entry.type.dbValue,
      units.shown(r.entry.currency, r.entry.amount),
      units.name(r.entry.currency),
      r.entry.description,
      r.entry.done ? 'بله' : 'خیر',
      r.entry.settledDate ?? '',
      r.entry.settleNote,
    ];

/// UTF-8 with BOM so Excel reads Persian correctly.
Uint8List buildCsv(List<ReportRow> rows, Units units) {
  String cell(Object v) {
    var s = '$v';
    // Stops user text from running as a spreadsheet formula.
    if (v is String && s.startsWith(RegExp(r'[=+\-@]'))) s = "'$s";
    return '"${s.replaceAll('"', '""')}"';
  }

  final lines = [_headers, for (final r in rows) _cells(r, units)]
      .map((line) => line.map(cell).join(','))
      .join('\r\n');
  return Uint8List.fromList(utf8.encode('\uFEFF$lines'));
}

Uint8List buildXlsx(List<ReportRow> rows, Units units) {
  final book = Excel.createExcel();
  final sheet = book[book.getDefaultSheet()!]..isRTL = true;
  sheet.appendRow([for (final h in _headers) TextCellValue(h)]);
  for (final r in rows) {
    sheet.appendRow([
      for (final v in _cells(r, units))
        v is double ? DoubleCellValue(v) : TextCellValue('$v')
    ]);
  }
  return Uint8List.fromList(book.encode()!);
}
