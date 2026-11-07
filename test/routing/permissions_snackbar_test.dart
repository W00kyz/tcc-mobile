import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/routing/map_home_screen.dart';
import 'package:route_monitor/routing/route_repository.dart';

import '../support/fake_route_repository.dart';

import 'map_home_harness.dart';

// Every access after the first: a required permission the worker took back
// shows one snackbar as the home opens. "Always" is optional, so it shows
// nothing.

Future<void> _pumpWith(WidgetTester tester, FakePermissions permissions) {
  return pumpHome(
    tester,
    homeWith(repositoryWith(null), permissions: permissions),
  );
}

/// A repository whose first day read waits for the test, to hold the home on
/// its loading skeleton.
class _GatedRepository extends FakeRouteRepository {
  final Completer<void> gate = Completer<void>();

  @override
  Future<MyDay> fetchMyDay() async {
    await gate.future;
    return super.fetchMyDay();
  }
}

void main() {
  testWidgets('the_snackbar_waits_for_the_day_to_settle', (tester) async {
    final repository = _GatedRepository();
    usePhoneSurface(tester);
    await tester.pumpWidget(
      homeWith(repository, permissions: FakePermissions(cameraGranted: false)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Still loading: the skeleton sheet would lift the snackbar to the half
    // line, and it would stay there once the start bar replaces the sheet.
    expect(find.text(AppStrings.permissionsMissingSnack), findsNothing);

    repository.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.permissionsMissingSnack), findsOneWidget);
  });

  testWidgets('a_missing_required_permission_shows_the_snackbar_once', (
    tester,
  ) async {
    await _pumpWith(tester, FakePermissions(cameraGranted: false));

    expect(find.text(AppStrings.permissionsMissingSnack), findsOneWidget);

    // Dismissed, then the states are read again: this mount never repeats.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.permissionsMissingSnack), findsNothing);
    await ProviderScope.containerOf(
      tester.element(find.byType(MapHomeScreen)),
    ).read(permissionStatesProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.permissionsMissingSnack), findsNothing);
  });

  testWidgets('no_snackbar_when_everything_is_granted', (tester) async {
    await _pumpWith(tester, FakePermissions());

    expect(find.text(AppStrings.permissionsMissingSnack), findsNothing);
  });

  testWidgets('a_missing_location_always_shows_nothing', (tester) async {
    await _pumpWith(tester, FakePermissions());

    expect(find.text(AppStrings.permissionsMissingSnack), findsNothing);
  });
}
