import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/live_approach.dart';
import 'package:route_monitor/routing/location_presence.dart';
import 'package:route_monitor/routing/route_providers.dart';
import 'package:route_monitor/routing/route_repository.dart';

import '../support/fake_location_presence.dart';

MyDay _day({String? routeStatus}) => MyDay(
  serviceDay: true,
  route: routeStatus == null
      ? null
      : RouteSummary(
          id: 'r1',
          fieldWorkerName: 'Ana',
          routeDate: DateTime.utc(2026, 11, 6),
          status: routeStatus,
          startedAt: null,
          currentBatch: 1,
          stops: const [],
        ),
  positionIntervalSeconds: 30,
  silenceWarningMinutes: 5,
  silenceReleaseMinutes: 10,
  serverTime: DateTime.utc(2026, 11, 6, 12),
);

/// Mounts a screen that watches the feed, as the home does, and returns the
/// container to read the providers from.
Future<ProviderContainer> _mount(
  WidgetTester tester,
  FakeLocationPresence presence, {
  String? routeStatus,
  ValueNotifier<bool>? shown,
}) async {
  addTearDown(presence.dispose);
  final visible = shown ?? ValueNotifier<bool>(true);
  addTearDown(visible.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        locationPresenceProvider.overrideWithValue(presence),
        myDayProvider.overrideWith(
          (ref) async => _day(routeStatus: routeStatus),
        ),
      ],
      child: ValueListenableBuilder<bool>(
        valueListenable: visible,
        builder: (context, isShown, _) => !isShown
            ? const SizedBox.shrink()
            : Consumer(
                builder: (context, ref, _) {
                  ref.watch(workerPositionFeedProvider);
                  final sharing = ref.watch(locationSharingProvider).value;
                  return Text(
                    'sharing: $sharing',
                    textDirection: TextDirection.ltr,
                  );
                },
              ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ProviderScope.containerOf(
    tester.element(find.byType(ValueListenableBuilder<bool>)),
  );
}

LatLng? _dot(ProviderContainer container) =>
    container.read(workerPositionProvider);

/// Walks the states the platform walks (the listener asserts the order).
Future<void> _lifecycle(WidgetTester tester, AppLifecycleState target) async {
  final path = target == AppLifecycleState.paused
      ? [AppLifecycleState.inactive, AppLifecycleState.hidden, target]
      : [AppLifecycleState.hidden, AppLifecycleState.inactive, target];
  // Two pumps: the listener's rebuild, then the async read it triggers.
  // ignore: cascade_invocations
  path.forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pump();
  await tester.pump();
}

void main() {
  group('locationSharingProvider', () {
    testWidgets('sharing_starts_true_when_the_presence_says_so', (
      tester,
    ) async {
      await _mount(tester, FakeLocationPresence(sharing: true));

      expect(find.text('sharing: true'), findsOneWidget);
    });

    testWidgets('sharing_turns_false_when_the_service_is_switched_off', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      await _mount(tester, presence);

      presence
        ..sharing = false
        ..emitServiceChange();
      await tester.pump();
      await tester.pump();

      expect(find.text('sharing: false'), findsOneWidget);
    });

    testWidgets('sharing_is_read_again_when_the_app_resumes', (tester) async {
      final presence = FakeLocationPresence(sharing: true);
      await _mount(tester, presence);

      await _lifecycle(tester, AppLifecycleState.paused);
      // The permission is revoked in the system settings while away.
      presence.sharing = false;
      await _lifecycle(tester, AppLifecycleState.resumed);

      expect(find.text('sharing: false'), findsOneWidget);
    });
  });

  group('stream and read failures', () {
    testWidgets('sharing_is_false_when_the_read_throws', (tester) async {
      final presence = FakeLocationPresence(sharing: true)
        ..isSharingThrows = true;
      await _mount(tester, presence);

      expect(find.text('sharing: false'), findsOneWidget);
    });

    testWidgets('sharing_is_false_when_a_later_read_throws', (tester) async {
      final presence = FakeLocationPresence(sharing: true);
      await _mount(tester, presence);

      presence
        ..isSharingThrows = true
        ..emitServiceChange();
      await tester.pump();
      await tester.pump();

      expect(find.text('sharing: false'), findsOneWidget);
    });

    testWidgets('a_failing_service_status_stream_is_not_an_unhandled_error', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      await _mount(tester, presence);

      presence.emitServiceChangeError();
      await tester.pump();

      expect(find.text('sharing: true'), findsOneWidget);
    });

    testWidgets('the_feed_survives_a_position_stream_error', (tester) async {
      final presence = FakeLocationPresence(sharing: true);
      final container = await _mount(tester, presence);

      // The GPS is switched off mid-stream: Geolocator errors the stream.
      presence.emitPositionError();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(_dot(container), isNull);
    });
  });

  group('workerPositionFeedProvider', () {
    testWidgets('feed_moves_the_worker_dot_while_sharing_without_a_route', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      final container = await _mount(tester, presence);

      presence.emitPosition(-7.21, -35.91);
      await tester.pump();

      expect(_dot(container), const LatLng(-7.21, -35.91));
    });

    testWidgets('feed_clears_the_dot_when_sharing_stops', (tester) async {
      final presence = FakeLocationPresence(sharing: true);
      final container = await _mount(tester, presence);
      presence.emitPosition(-7.21, -35.91);
      await tester.pump();

      presence
        ..sharing = false
        ..emitServiceChange();
      await tester.pump();
      await tester.pump();

      expect(_dot(container), isNull);
    });

    testWidgets('feed_stays_off_while_the_route_is_in_progress', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      final container = await _mount(
        tester,
        presence,
        routeStatus: 'IN_PROGRESS',
      );

      expect(find.text('sharing: true'), findsOneWidget);
      expect(presence.positionListens, 0);
      presence.emitPosition(-7.21, -35.91);
      await tester.pump();
      expect(_dot(container), isNull);
    });

    testWidgets('feed_cancels_its_subscription_in_the_background', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      await _mount(tester, presence);
      expect(presence.positionListens, 1);

      await _lifecycle(tester, AppLifecycleState.paused);

      expect(presence.positionListens, 0);
      // Leaves the shared binding as it found it.
      await _lifecycle(tester, AppLifecycleState.resumed);
    });

    testWidgets('feed_cancels_its_subscription_when_the_watcher_unmounts', (
      tester,
    ) async {
      final presence = FakeLocationPresence(sharing: true);
      final shown = ValueNotifier<bool>(true);
      await _mount(tester, presence, shown: shown);
      expect(presence.positionListens, 1);

      // The home leaves the tree (e.g. a logout redirect to /entrar) while
      // the app, and so its ProviderScope, lives on.
      shown.value = false;
      await tester.pump();

      expect(presence.positionListens, 0);
    });

    testWidgets(
      'feed_clears_a_stale_dot_when_it_is_mounted_while_not_sharing',
      (
        tester,
      ) async {
        final presence = FakeLocationPresence();
        final shown = ValueNotifier<bool>(false);
        final container = await _mount(tester, presence, shown: shown);
        // Sharing is already known to be off, and a fix from before is left.
        container.listen(locationSharingProvider, (_, _) {});
        await tester.pump();
        await tester.pump();
        expect(container.read(locationSharingProvider).value, isFalse);
        container
            .read(workerPositionProvider.notifier)
            .update(const LatLng(-7.21, -35.91));

        shown.value = true;
        await tester.pump();
        await tester.pump();

        expect(_dot(container), isNull);
      },
    );
  });
}
