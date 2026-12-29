import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/enums.dart';

/// Money is always stored in toman; rial is only a display and input unit.
class Units {
  const Units(this.rial, [this.hidden = false]);
  final bool rial, hidden;

  double _factor(Currency c) => c == Currency.toman && rial ? 10 : 1;
  String name(Currency c) => c == Currency.toman && rial ? 'ریال' : c.unit;
  double shown(Currency c, double stored) => stored * _factor(c);
  double stored(Currency c, double typed) => typed / _factor(c);
  String _number(Currency c, double stored) =>
      NumberFormat.decimalPattern('fa').format(shown(c, stored));
  String amount(Currency c, double stored) =>
      hidden ? '•••' : _number(c, stored);
  String format(Currency c, double stored) => '${amount(c, stored)} ${name(c)}';

  /// Never masked: for text that gets saved.
  String plain(Currency c, double stored) => '${_number(c, stored)} ${name(c)}';
}

class UnitsSetting extends Notifier<Units> {
  static const _key = 'rial';

  @override
  Units build() {
    _load();
    return const Units(false);
  }

  Future<void> _load() async {
    final saved = await SharedPreferencesAsync().getBool(_key);
    if (saved != null) state = Units(saved, state.hidden);
  }

  Future<void> setRial(bool rial) async {
    state = Units(rial, state.hidden);
    await SharedPreferencesAsync().setBool(_key, rial);
  }

  void toggleHidden() => state = Units(state.rial, !state.hidden);
}

final unitsProvider = NotifierProvider<UnitsSetting, Units>(UnitsSetting.new);
