import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/account/account_screen.dart';
import '../../presentation/persons/people_screen.dart';
import '../../presentation/bank/bank_screen.dart';
import '../../presentation/rent/rent_screen.dart';
import '../../presentation/dashboard/dashboard_screen.dart';
import '../../presentation/reports/reports_screen.dart';
import '../../presentation/settings/settings_screen.dart';
import '../../presentation/shared/adaptive_shell.dart';

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => screen)]);

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) =>
          RentReminder(child: AdaptiveShell(shell: shell)),
      branches: [
        _branch('/', const DashboardScreen()),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/people',
              builder: (_, _) => const PeopleScreen(),
              routes: [
                GoRoute(
                    path: ':id',
                    builder: (_, s) =>
                        AccountScreen(int.parse(s.pathParameters['id']!))),
              ]),
        ]),
        _branch('/rent', const RentScreen()),
        _branch('/bank', const BankScreen()),
        _branch('/reports', const ReportsScreen()),
        _branch('/settings', const SettingsScreen()),
      ],
    ),
  ]);
  ref.onDispose(router.dispose);
  return router;
});
