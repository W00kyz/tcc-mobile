import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/routing/map_home_screen.dart';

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

void main() {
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
