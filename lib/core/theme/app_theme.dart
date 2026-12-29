import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LedgerColors extends ThemeExtension<LedgerColors> {
  const LedgerColors({required this.debt, required this.credit});
  final Color debt, credit;

  @override
  LedgerColors copyWith({Color? debt, Color? credit}) =>
      LedgerColors(debt: debt ?? this.debt, credit: credit ?? this.credit);

  @override
  LedgerColors lerp(LedgerColors? other, double t) => other == null
      ? this
      : LedgerColors(
          debt: Color.lerp(debt, other.debt, t)!,
          credit: Color.lerp(credit, other.credit, t)!);
}

ThemeData buildTheme(Brightness brightness,
    [Color seed = const Color(0xFF0F766E)]) {
  final dark = brightness == Brightness.dark;
  final page = dark ? const Color(0xFF0F1414) : const Color(0xFFF4F6F8);
  final card = Colors.white.withValues(alpha: dark ? 0.08 : 0.60);
  final scheme = ColorScheme.fromSeed(
      seedColor: seed, brightness: brightness);
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: page,
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
    navigationRailTheme: const NavigationRailThemeData(backgroundColor: Colors.transparent),
    navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.transparent, elevation: 0),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
              color: Colors.white.withValues(alpha: dark ? 0.14 : 0.9))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    extensions: [
      LedgerColors(
          debt: dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828),
          credit: dark ? const Color(0xFF81C995) : const Color(0xFF2E7D32)),
    ],
  );
}

class ThemeModeSetting extends Notifier<ThemeMode> {
  static const _key = 'themeMode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final saved = await SharedPreferencesAsync().getString(_key);
    if (saved != null) state = ThemeMode.values.byName(saved);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await SharedPreferencesAsync().setString(_key, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeSetting, ThemeMode>(ThemeModeSetting.new);
