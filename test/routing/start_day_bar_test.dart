import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/routing/day_state_panels.dart';
import 'package:route_monitor/routing/route_providers.dart';
import 'package:route_monitor/routing/route_repository.dart';
import 'package:route_monitor/routing/start_availability.dart';

import '../support/fake_location_presence.dart';
import '../support/fake_route_repository.dart';
import 'map_home_harness.dart';

// The start button out of hours (spec §2): disabled before the opening, a
// ticking countdown in the last 5 minutes, enabled again at zero, and a
// disabled "Rota finalizada" on a finished route. The clock is injected.

final _opensAt = DateTime.utc(2026, 11, 2, 10);

/// A service day whose workday opens at [_opensAt]; the server clock reads
/// like the device clock (offset zero).
MyDay _dayOpeningAt10({RouteSummary? route, bool workdayOver = false}) => MyDay(
  serviceDay: true,
  route: route,
  workdayOver: workdayOver,
  positionIntervalSeconds: 60,
  silenceWarningMinutes: 30,
  silenceReleaseMinutes: 45,
  serverTime: DateTime.utc(2026, 11, 2, 9),
  startOpensAt: _opensAt,
);

Finder _button(String label) => find.widgetWithText(FilledButton, label);

bool _isEnabled(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(_button(label)).onPressed != null;

void main() {
  late DateTime now;

  Widget home(FakeRouteRepository repository) =>
      homeWith(repository, startClock: () => now);

  setUp(() => now = DateTime.utc(2026, 11, 2, 9));

  testWidgets('start_button_is_disabled_before_the_workday', (tester) async {
    await pumpHome(tester, home(FakeRouteRepository(_dayOpeningAt10())));

    // The reason is the button's own label, not a chip beside it.
    expect(_button(AppStrings.routeStartNotOpenYet), findsOneWidget);
    expect(_isEnabled(tester, AppStrings.routeStartNotOpenYet), isFalse);
    expect(_button(AppStrings.routeStartButton), findsNothing);
    expect(find.textContaining('Abre em'), findsNothing);
  });

  testWidgets('the_workday_over_reason_is_the_button_label', (tester) async {
    await pumpHome(
      tester,
      home(FakeRouteRepository(_dayOpeningAt10(workdayOver: true))),
    );

    expect(find.text(AppStrings.routeWorkdayOver), findsOneWidget);
    expect(_button(AppStrings.routeWorkdayOver), findsOneWidget);
    expect(_isEnabled(tester, AppStrings.routeWorkdayOver), isFalse);
    expect(_button(AppStrings.routeStartButton), findsNothing);
  });

  testWidgets('start_button_shows_a_ticking_countdown_in_the_last_5_minutes', (
    tester,
  ) async {
    now = DateTime.utc(2026, 11, 2, 9, 55, 28);
    await pumpHome(tester, home(FakeRouteRepository(_dayOpeningAt10())));

    expect(find.text('Abre em 04:32'), findsOneWidget);
    expect(_button(AppStrings.routeStartNotOpenYet), findsNothing);
    expect(_isEnabled(tester, 'Abre em 04:32'), isFalse);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Abre em 04:31'), findsOneWidget);
    expect(find.text('Abre em 04:32'), findsNothing);
  });

  testWidgets('the_reason_gives_way_to_the_countdown_when_the_window_opens', (
    tester,
  ) async {
    now = DateTime.utc(2026, 11, 2, 9, 50);
    await pumpHome(tester, home(FakeRouteRepository(_dayOpeningAt10())));
    expect(_button(AppStrings.routeStartNotOpenYet), findsOneWidget);

    now = DateTime.utc(2026, 11, 2, 9, 55);
    await tester.pump(const Duration(minutes: 5));

    expect(find.text(AppStrings.routeStartNotOpenYet), findsNothing);
    expect(find.text('Abre em 05:00'), findsOneWidget);
  });

  testWidgets('start_button_enables_and_reloads_the_day_at_zero', (
    tester,
  ) async {
    now = DateTime.utc(2026, 11, 2, 9, 59, 58);
    final repository = FakeRouteRepository(_dayOpeningAt10());
    await pumpHome(tester, home(repository));
    expect(repository.fetchCount, 1);

    now = _opensAt;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(repository.fetchCount, 2);
    expect(_isEnabled(tester, AppStrings.routeStartButton), isTrue);
    expect(find.textContaining('Abre em'), findsNothing);

    // The countdown is over: no further tick reloads the day again.
    await tester.pump(const Duration(seconds: 10));
    expect(repository.fetchCount, 2);
  });

  testWidgets('start_button_label_is_the_location_reason_while_gps_is_off', (
    tester,
  ) async {
    now = _opensAt;
    await pumpHome(
      tester,
      homeWith(
        FakeRouteRepository(_dayOpeningAt10()),
        startClock: () => now,
        locationPresence: FakeLocationPresence(),
      ),
    );

    expect(_button(AppStrings.routeStartLocationOff), findsOneWidget);
    expect(_isEnabled(tester, AppStrings.routeStartLocationOff), isFalse);
    expect(_button(AppStrings.routeStartButton), findsNothing);
  });

  testWidgets('button_enables_when_location_comes_back', (tester) async {
    now = _opensAt;
    final presence = FakeLocationPresence();
    await pumpHome(
      tester,
      homeWith(
        FakeRouteRepository(_dayOpeningAt10()),
        startClock: () => now,
        locationPresence: presence,
      ),
    );
    expect(_isEnabled(tester, AppStrings.routeStartLocationOff), isFalse);

    presence
      ..sharing = true
      ..emitServiceChange();
    await tester.pumpAndSettle();

    expect(_button(AppStrings.routeStartLocationOff), findsNothing);
    expect(_isEnabled(tester, AppStrings.routeStartButton), isTrue);
  });

  testWidgets('paused_route_shows_continuar_rota_enabled', (tester) async {
    final paused = routeWith(
      status: 'PAUSED',
      stops: [stopWith(id: 's1', status: 'RELEASED')],
    );
    // Before the opening, even: the opening only holds a first start.
    await pumpHome(
      tester,
      home(FakeRouteRepository(_dayOpeningAt10(route: paused))),
    );

    expect(_button(AppStrings.dayResumeButton), findsOneWidget);
    expect(_isEnabled(tester, AppStrings.dayResumeButton), isTrue);
  });

  testWidgets('done_route_shows_a_disabled_rota_finalizada_button', (
    tester,
  ) async {
    final done = routeWith(
      status: 'DONE',
      stops: [stopWith(id: 's1', status: 'DONE')],
    );
    await pumpHome(tester, home(FakeRouteRepository(myDayWith(done))));

    expect(_button(AppStrings.routeFinishedButton), findsOneWidget);
    expect(_isEnabled(tester, AppStrings.routeFinishedButton), isFalse);
  });

  testWidgets('no_start_bar_on_a_non_service_day', (tester) async {
    await pumpHome(
      tester,
      home(FakeRouteRepository(myDayWith(null, serviceDay: false))),
    );

    expect(find.text(AppStrings.dayNoService), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('countdown_timer_is_cancelled_on_dispose', (tester) async {
    now = DateTime.utc(2026, 11, 2, 9, 59, 58);
    final repository = FakeRouteRepository(_dayOpeningAt10());
    await pumpHome(tester, home(repository));

    await tester.pumpWidget(const SizedBox.shrink());
    now = _opensAt;
    await tester.pump(const Duration(seconds: 10));

    // A live timer would have hit zero and reloaded the day (and flutter_test
    // fails a test that ends with a timer pending).
    expect(repository.fetchCount, 1);
  });

  group('a parent that rebuilds the button often', () {
    late int reloads;
    late ValueNotifier<Duration?> countdown;

    /// The button as the home feeds it: `countdown` recomputed from the
    /// clock on every rebuild, null once the clock crosses zero.
    Future<void> pumpButton(WidgetTester tester, Duration left) async {
      reloads = 0;
      countdown = ValueNotifier<Duration?>(left);
      addTearDown(countdown.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            startClockProvider.overrideWithValue(() => now),
            myDayProvider.overrideWith((ref) async {
              reloads++;
              return _dayOpeningAt10();
            }),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                // Mounted, as the home keeps it, so invalidating reloads.
                ref.watch(myDayProvider);
                return ValueListenableBuilder<Duration?>(
                  valueListenable: countdown,
                  builder: (_, left, _) => StartDayButton(
                    label: AppStrings.routeStartButton,
                    enabled: left == null,
                    countdown: left,
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    /// One parent rebuild per [step], each fed what the clock now says.
    Future<void> rebuildEvery(
      WidgetTester tester,
      Duration step,
      DateTime deadline, {
      required int times,
    }) async {
      for (var i = 0; i < times; i++) {
        now = now.add(step);
        final left = deadline.difference(now);
        countdown.value = left > Duration.zero ? left : null;
        await tester.pump(step);
      }
    }

    testWidgets('reloads_the_day_once_when_a_rebuild_sees_zero', (
      tester,
    ) async {
      now = DateTime.utc(2026, 11, 2, 9, 59, 57);
      await pumpButton(tester, const Duration(seconds: 3));
      await tester.pump();
      expect(reloads, 1);

      // One rebuild still inside the window, then one that sees the clock
      // past zero at t = 600 ms — strictly before the 1 s tick is due, so
      // only the rebuild can reload the day.
      await rebuildEvery(
        tester,
        const Duration(milliseconds: 300),
        _opensAt,
        times: 1,
      );
      now = _opensAt.add(const Duration(seconds: 1));
      countdown.value = null;
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 5));

      expect(reloads, 2);
      expect(_isEnabled(tester, AppStrings.routeStartButton), isTrue);
    });

    testWidgets('keeps_ticking_and_reloads_once_when_the_tick_sees_zero', (
      tester,
    ) async {
      now = DateTime.utc(2026, 11, 2, 9, 59, 57);
      await pumpButton(tester, const Duration(seconds: 3));
      await tester.pump();
      await rebuildEvery(
        tester,
        const Duration(milliseconds: 300),
        _opensAt,
        times: 4,
      );
      expect(find.textContaining('Abre em 00:0'), findsOneWidget);

      // The parent goes quiet: the tick alone crosses zero, then a late
      // rebuild with no countdown must not reload a second time.
      now = _opensAt.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect(reloads, 2);
      countdown.value = null;
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));

      expect(reloads, 2);
    });

    testWidgets('resumes_ticking_when_the_reloaded_day_still_has_time_left', (
      tester,
    ) async {
      now = DateTime.utc(2026, 11, 2, 9, 59, 57);
      await pumpButton(tester, const Duration(seconds: 3));
      await tester.pump();

      // The tick alone reaches zero and reloads the day (reloads == 2)...
      now = _opensAt;
      await tester.pump(const Duration(seconds: 3));
      expect(reloads, 2);

      // ...and the reloaded day, with a fresh server offset, still has a
      // fraction of a second to go: the button must keep counting.
      countdown.value = const Duration(milliseconds: 700);
      await tester.pump();
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(reloads, 3);

      // Once per zero: nothing keeps ticking afterwards.
      countdown.value = null;
      await tester.pump(const Duration(seconds: 5));
      expect(reloads, 3);
    });
  });
}
