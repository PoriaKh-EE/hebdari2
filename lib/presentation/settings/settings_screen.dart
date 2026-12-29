import 'package:flutter/material.dart';
import '../shared/glass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/money.dart';
import '../../core/prefs.dart';
import '../../domain/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/options.dart';
import 'data_tile.dart';
import 'profiles_tile.dart';
import 'security_tile.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassScaffold(
        appBar: AppBar(title: const Text('تنظیمات')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('ظاهر برنامه'),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('سیستم')),
              ButtonSegment(value: ThemeMode.light, label: Text('روشن')),
              ButtonSegment(value: ThemeMode.dark, label: Text('تیره')),
            ],
            selected: {ref.watch(themeModeProvider)},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).set(s.first),
          ),
          const SizedBox(height: 24),
          const SecurityTile(),
          const SizedBox(height: 24),
          const Text('پروفایل‌ها'),
          const ProfilesTile(),
          const SizedBox(height: 24),
          const Text('پشتیبان‌گیری'),
          const DataTile(),
          const SizedBox(height: 24),
          SwitchListTile(
              title: const Text('پنجره یادآوری اجاره'),
              value: ref.watch(optionsProvider).popup,
              onChanged: (v) =>
                  ref.read(optionsProvider.notifier).set(popup: v)),
          const Text('یادآوری چند روز قبل از سررسید'),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('همان روز')),
              ButtonSegment(value: 3, label: Text('۳ روز')),
              ButtonSegment(value: 7, label: Text('۷ روز')),
              ButtonSegment(value: 14, label: Text('۱۴ روز')),
            ],
            selected: {ref.watch(optionsProvider).remindDays},
            onSelectionChanged: (s) =>
                ref.read(optionsProvider.notifier).set(remindDays: s.first),
          ),
          const SizedBox(height: 24),
          const Text('رنگ برنامه'),
          Wrap(children: [
            for (var i = 0; i < accents.length; i++)
              IconButton(
                  iconSize: 36,
                  color: accents[i],
                  icon: Icon(ref.watch(prefsProvider).accent == i
                      ? Icons.check_circle
                      : Icons.circle),
                  onPressed: () =>
                      ref.read(prefsProvider.notifier).set(accent: i)),
          ]),
          const SizedBox(height: 16),
          const Text('اندازه نوشته'),
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 0.9, label: Text('کوچک')),
              ButtonSegment(value: 1.0, label: Text('عادی')),
              ButtonSegment(value: 1.15, label: Text('بزرگ')),
            ],
            selected: {ref.watch(prefsProvider).textScale},
            onSelectionChanged: (s) =>
                ref.read(prefsProvider.notifier).set(textScale: s.first),
          ),
          const SizedBox(height: 16),
          const Text('ارز پیش‌فرض تراکنش جدید'),
          SegmentedButton<Currency>(
            segments: [
              for (final c in Currency.values)
                ButtonSegment(
                    value: c, label: Text(ref.watch(unitsProvider).name(c))),
            ],
            selected: {ref.watch(prefsProvider).currency},
            onSelectionChanged: (s) =>
                ref.read(prefsProvider.notifier).set(currency: s.first),
          ),
          const SizedBox(height: 16),
          const Text('واحد پول'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('تومان')),
              ButtonSegment(value: true, label: Text('ریال')),
            ],
            selected: {ref.watch(unitsProvider).rial},
            onSelectionChanged: (s) =>
                ref.read(unitsProvider.notifier).setRial(s.first),
          ),
        ]),
      );
}
