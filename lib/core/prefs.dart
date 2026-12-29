import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/enums.dart';

const accents = [
  Color(0xFF0F766E),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFFD97706),
];

typedef Prefs = ({int accent, double textScale, Currency currency});

class PrefsSetting extends Notifier<Prefs> {
  @override
  Prefs build() {
    _load();
    return (accent: 0, textScale: 1.0, currency: Currency.toman);
  }

  Future<void> _load() async {
    final p = SharedPreferencesAsync();
    final accent = await p.getInt('accent') ?? 0;
    final scale = await p.getDouble('textScale') ?? 1.0;
    final currency = await p.getString('currency') ?? 'toman';
    state = (
      accent: accent,
      textScale: scale,
      currency: Currency.values.byName(currency)
    );
  }

  Future<void> set({int? accent, double? textScale, Currency? currency}) async {
    state = (
      accent: accent ?? state.accent,
      textScale: textScale ?? state.textScale,
      currency: currency ?? state.currency
    );
    final p = SharedPreferencesAsync();
    await p.setInt('accent', state.accent);
    await p.setDouble('textScale', state.textScale);
    await p.setString('currency', state.currency.name);
  }
}

final prefsProvider = NotifierProvider<PrefsSetting, Prefs>(PrefsSetting.new);
