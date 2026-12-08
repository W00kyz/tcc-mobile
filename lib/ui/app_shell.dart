import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:route_monitor/appeals/appeals_screen.dart';
import 'package:route_monitor/l10n/strings.dart';

/// The frame of the two tabs, Rota and Contestações: the active branch above
/// a Material 3 bottom bar. Full-screen flows (scan, photos, notifications,
/// forms) are pushed on the root navigator, so the bar is only ever on a tab.
///
///     StatefulShellRoute(
///       builder: (_, _, shell) => AppShell(navigationShell: shell),
///       navigatorContainerBuilder: (_, shell, kids) => FadingBranches(...),
///       branches: [...],
///     )
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      // INTENTIONAL: go_router does not return to the first branch on back,
      // so without this the system back on Contestações would close the app.
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: _backToFirstTab,
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _select,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(Icons.route),
              label: AppStrings.tabRoute,
            ),
            _appealsDestination(watchAppealableCount(ref)),
          ],
        ),
      ),
    );
  }

  void _backToFirstTab(bool didPop, Object? result) {
    if (!didPop) navigationShell.goBranch(0);
  }

  /// Tapping the tab already open returns it to its first screen.
  void _select(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  NavigationDestination _appealsDestination(int count) {
    return NavigationDestination(
      icon: _badged(const Icon(Icons.flag_outlined), count),
      selectedIcon: _badged(const Icon(Icons.flag), count),
      label: AppStrings.tabAppeals,
    );
  }

  Widget _badged(Widget icon, int count) {
    if (count == 0) return icon;
    return Badge(label: Text('$count'), child: icon);
  }
}
