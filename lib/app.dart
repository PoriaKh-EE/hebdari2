import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:persian_datetime_picker/persian_datetime_picker.dart';
import 'core/prefs.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'presentation/shared/lock_gate.dart';

class HesabdariApp extends ConsumerWidget {
  const HesabdariApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    return MaterialApp.router(
        title: 'حسابداری',
        debugShowCheckedModeBanner: false,
        // The fa locale switches the whole app to RTL.
        locale: const Locale('fa', 'IR'),
        supportedLocales: const [Locale('fa', 'IR')],
        localizationsDelegates: const [
          PersianMaterialLocalizations.delegate,
          PersianCupertinoLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: buildTheme(Brightness.light, accents[prefs.accent]),
        darkTheme: buildTheme(Brightness.dark, accents[prefs.accent]),
        themeMode: ref.watch(themeModeProvider),
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) => MediaQuery(
          data: prefs.textScale == 1
              ? MediaQuery.of(context)
              : MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(prefs.textScale)),
          child: LockGate(child: child!),
        ),
      );
  }
}
