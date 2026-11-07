import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/live_approach.dart';
import 'package:route_monitor/routing/map_home_screen.dart';

import '../support/fake_location_presence.dart';
import 'map_home_harness.dart';

const LatLng _dot = LatLng(-7.2155, -35.9155);

Finder _button() => find.byType(FloatingActionButton);

FloatingActionButton _fab(WidgetTester tester) =>
    tester.widget<FloatingActionButton>(_button());

/// Where the home's map is centred, read from its own controller.
LatLng _center(WidgetTester tester) =>
    tester.widget<CampusMap>(find.byType(CampusMap)).controller!.camera.center;

Future<FakeLocationPresence> _pumpWith(
  WidgetTester tester, {
  required bool sharing,
}) async {
  final presence = FakeLocationPresence(sharing: sharing);
  addTearDown(presence.dispose);
  await pumpHome(
    tester,
    homeWith(repositoryWith(null), locationPresence: presence),
  );
  return presence;
}

Future<void> _setSharing(
  WidgetTester tester,
  FakeLocationPresence presence, {
  required bool sharing,
}) async {
  presence
    ..sharing = sharing
    ..emitServiceChange();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('button_is_disabled_without_shared_location', (tester) async {
    await _pumpWith(tester, sharing: false);

    expect(_fab(tester).onPressed, isNull);
    expect(_fab(tester).tooltip, AppStrings.myPositionOffTooltip);
  });

  testWidgets('button_enables_when_location_starts_being_shared', (
    tester,
  ) async {
    final presence = await _pumpWith(tester, sharing: false);

    await _setSharing(tester, presence, sharing: true);

    expect(_fab(tester).onPressed, isNotNull);
    expect(_fab(tester).tooltip, AppStrings.myPositionTooltip);
  });

  testWidgets('tapping_centers_the_map_on_the_worker_dot', (tester) async {
    await _pumpWith(tester, sharing: true);
    ProviderScope.containerOf(
      tester.element(find.byType(MapHomeScreen)),
    ).read(workerPositionProvider.notifier).update(_dot);
    await tester.pumpAndSettle();
    expect(_center(tester), isNot(_dot));

    await tester.tap(_button());
    await tester.pumpAndSettle();

    expect(_center(tester), _dot);
  });

  testWidgets('button_disables_again_when_the_gps_is_switched_off', (
    tester,
  ) async {
    final presence = await _pumpWith(tester, sharing: true);
    expect(_fab(tester).onPressed, isNotNull);

    await _setSharing(tester, presence, sharing: false);

    expect(_fab(tester).onPressed, isNull);
    expect(_fab(tester).tooltip, AppStrings.myPositionOffTooltip);
  });
}
