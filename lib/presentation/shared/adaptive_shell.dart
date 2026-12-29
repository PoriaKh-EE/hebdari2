import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../rent/rent_screen.dart';
import 'glass.dart';

const _barHeight = 56.0;

const _items = [
  (Icons.space_dashboard_outlined, Icons.space_dashboard, 'داشبورد'),
  (Icons.people_alt_outlined, Icons.people_alt, 'اشخاص'),
  (Icons.home_work_outlined, Icons.home_work, 'اجاره'),
  (Icons.account_balance_outlined, Icons.account_balance, 'بانک'),
  (Icons.insights_outlined, Icons.insights, 'گزارش‌ها'),
  (Icons.tune_outlined, Icons.tune, 'تنظیمات'),
];

/// Floating glass bar on phones, glass rail on wide windows.
class AdaptiveShell extends ConsumerWidget {
  const AdaptiveShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueRentProvider).length;
    Widget badge(IconData i, String label) => label == 'اجاره' && due > 0
        ? Badge.count(count: due, child: Icon(i))
        : Icon(i);
    // A landscape phone is wide but too short for the rail.
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 720 && size.height >= 560;
    void go(int i) =>
        shell.goBranch(i, initialLocation: i == shell.currentIndex);

    return GlassScaffold(
      body: Row(children: [
        if (wide)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Glass(
              child: NavigationRail(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: go,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final (icon, active, label) in _items)
                    NavigationRailDestination(
                        icon: badge(icon, label),
                        selectedIcon: Icon(active),
                        label: Text(label)),
                ],
              ),
            ),
          ),
        Expanded(child: wide ? shell : _floating(context, badge, go)),
      ]),
    );
  }

  /// Content scrolls behind a slim glass bar.
  Widget _floating(BuildContext context,
      Widget Function(IconData, String) badge, void Function(int) go) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom > 0;
    final gap = media.viewPadding.bottom + 10;
    final reserved = keyboard ? 0.0 : gap + _barHeight;
    final scheme = Theme.of(context).colorScheme;

    return Stack(children: [
      // Tells pages and their buttons to stay clear of the bar.
      Positioned.fill(
        child: MediaQuery(
          data: media.copyWith(
              padding: media.padding.copyWith(bottom: reserved),
              viewPadding: media.viewPadding.copyWith(bottom: reserved)),
          child: shell,
        ),
      ),
      if (!keyboard)
        Positioned(
          left: 16,
          right: 16,
          bottom: gap,
          height: _barHeight,
          child: Center(
           child: SizedBox(
            width: 520,
            child: Glass(
            child: Row(children: [
              for (final (i, (icon, active, label)) in _items.indexed)
                Expanded(
                  child: Tooltip(
                    message: label,
                    child: InkResponse(
                      onTap: () => go(i),
                      child: Semantics(
                        selected: i == shell.currentIndex,
                        label: label,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: i == shell.currentIndex
                                ? scheme.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: IconTheme.merge(
                              data: IconThemeData(
                                  size: 22,
                                  color: i == shell.currentIndex
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurfaceVariant),
                              child: badge(
                                  i == shell.currentIndex ? active : icon,
                                  label),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
           ),
          ),
        ),
    ]);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.message, {super.key});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 72, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 16),
          Text(message, style: Theme.of(context).textTheme.titleMedium),
        ]),
      );
}

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen(this.title, this.icon, {super.key});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: EmptyState(icon, 'در مرحله بعد'),
      );
}
