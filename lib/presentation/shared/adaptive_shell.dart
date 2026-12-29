import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../rent/rent_screen.dart';
import 'glass.dart';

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
    final wide = MediaQuery.sizeOf(context).width >= 720;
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
        Expanded(
            child: Column(children: [
          Expanded(child: shell),
          if (!wide)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Glass(
                  child: NavigationBar(
                    selectedIndex: shell.currentIndex,
                    onDestinationSelected: go,
                    destinations: [
                      for (final (icon, active, label) in _items)
                        NavigationDestination(
                            icon: badge(icon, label),
                            selectedIcon: Icon(active),
                            label: label),
                    ],
                  ),
                ),
              ),
            ),
        ])),
      ]),
    );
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
