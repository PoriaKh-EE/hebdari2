import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/utils/text.dart';

/// Accepts Persian or Latin digits and groups thousands while typing.
class _Grouping extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue v) {
    final parts = toLatinDigits(v.text)
        .replaceAll('٫', '.')
        .replaceAll(RegExp(r'[^0-9.]'), '')
        .split('.');
    final whole = parts.first
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    final text = parts.length > 1 ? '$whole.${parts[1]}' : whole;
    return TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

double parseAmount(String s) => double.tryParse(s.replaceAll(',', '')) ?? 0;

class AmountField extends StatelessWidget {
  const AmountField(
      {super.key, required this.unit, required this.onChanged, this.initial});
  final String unit;
  final double? initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final start = initial == null
        ? ''
        : _Grouping()
            .formatEditUpdate(
                TextEditingValue.empty,
                TextEditingValue(
                    text: initial! % 1 == 0 ? '${initial!.toInt()}' : '$initial'))
            .text;
    return TextFormField(
      initialValue: start,
      autofocus: true,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      style: Theme.of(context).textTheme.headlineMedium,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_Grouping()],
      decoration: InputDecoration(labelText: 'مبلغ ($unit)'),
      onChanged: onChanged,
    );
  }
}
