import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/routing/live_approach.dart';
import 'package:route_monitor/routing/map_home_screen.dart';

import '../support/fake_location_presence.dart';
import 'map_home_harness.dart';

// The map never asks for the location permission: the real location service
// opens the OS dialog when it is denied, so the home must not read it unless
// the worker is already sharing.

void main() {
  testWidgets('mounting_the_home_without_shared_location_never_reads_gps', (
    tester,
  ) async {
    final service = FakeLocationService();
    final presence = FakeLocationPresence();
    addTearDown(presence.dispose);

    await pumpHome(
      tester,
      homeWith(
        repositoryWith(null),
        locationService: service,
        locationPresence: presence,
      ),
    );

    expect(service.reads, 0);
  });

  testWidgets('recenter_with_a_stale_sharing_state_never_reads_gps', (
    tester,
  ) async {
    final service = FakeLocationService();
    final presence = FakeLocationPresence(sharing: true);
    addTearDown(presence.dispose);
    await pumpHome(
      tester,
      homeWith(
        repositoryWith(null),
        locationService: service,
        locationPresence: presence,
      ),
    );
    final readsAtMount = service.reads;
    ProviderScope.containerOf(
      tester.element(find.byType(MapHomeScreen)),
    ).read(workerPositionProvider.notifier).clear();
    // Revoked, but the service-change event has not reached the home yet.
    presence.sharing = false;

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(service.reads, readsAtMount);
    expect(find.text(AppStrings.routeLocationUnavailable), findsOneWidget);
  });
}
