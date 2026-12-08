import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:route_monitor/appeals/appeal_api.dart';
import 'package:route_monitor/appeals/appeal_providers.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/ui/app_shell.dart';
import 'package:route_monitor/ui/fading_branches.dart';

/// A counter that lives in the Rota branch, to prove its state survives a
/// round trip through the other tab.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _value = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => _value++),
    child: Text('mapa $_value'),
  );
}

class _PushButton extends StatelessWidget {
  const _PushButton();

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => context.push('/x'),
    child: const Text('abrir'),
  );
}

AppealableStop _stop(String id) => AppealableStop(
  routeStopId: id,
  servicePointName: 'Ponto $id',
  buildingName: 'Bloco',
  floorLabel: null,
  releaseReason: 'ABSENT',
  deadline: DateTime(2026, 11, 7),
);

Future<void> _pumpShell(WidgetTester tester, {int appealable = 0}) async {
  final router = GoRouter(
    initialLocation: '/rota',
    routes: [
      StatefulShellRoute(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        navigatorContainerBuilder: (_, shell, children) => FadingBranches(
          currentIndex: shell.currentIndex,
          children: children,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/rota',
                builder: (_, _) => const Column(
                  children: [_Counter(), _PushButton()],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/contestacoes',
                builder: (_, _) => const Text('lista'),
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: '/x', builder: (_, _) => const Text('tela cheia')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appealEligibleProvider.overrideWith(
          (ref) async => [for (var i = 0; i < appealable; i++) _stop('s$i')],
        ),
        localReleasedNoticesProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows_rota_and_contestacoes_destinations_with_rota_selected', (
    tester,
  ) async {
    await _pumpShell(tester);

    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 0);
    expect(bar.destinations, hasLength(2));
    expect(find.text(AppStrings.tabRoute), findsOneWidget);
    expect(find.text(AppStrings.tabAppeals), findsOneWidget);
  });

  testWidgets('tapping_contestacoes_shows_its_branch_and_keeps_the_map_state', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.tap(find.text('mapa 0'));
    await tester.pump();
    expect(find.text('mapa 1'), findsOneWidget);

    await tester.tap(find.text(AppStrings.tabAppeals));
    await tester.pumpAndSettle();
    expect(find.text('lista'), findsOneWidget);

    await tester.tap(find.text(AppStrings.tabRoute));
    await tester.pumpAndSettle();
    expect(find.text('mapa 1'), findsOneWidget);
  });

  testWidgets('appealable_count_badges_the_contestacoes_icon', (tester) async {
    await _pumpShell(tester, appealable: 3);

    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a_pushed_full_screen_route_hides_the_bar', (tester) async {
    await _pumpShell(tester);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('tela cheia'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  group('system back', () {
    final closedApp = <MethodCall>[];

    setUp(() {
      closedApp.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'SystemNavigator.pop') closedApp.add(call);
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('system_back_on_contestacoes_returns_to_rota', (tester) async {
      await _pumpShell(tester);
      await tester.tap(find.text(AppStrings.tabAppeals));
      await tester.pumpAndSettle();
      expect(find.text('lista'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('mapa 0'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(closedApp, isEmpty);
    });

    testWidgets('system_back_on_rota_is_not_intercepted', (tester) async {
      await _pumpShell(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(closedApp, hasLength(1));
    });
  });
}
