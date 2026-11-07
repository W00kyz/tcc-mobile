import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/routing/map_home_screen.dart';

import '../support/fake_location_presence.dart';
import '../support/fake_route_repository.dart';
import 'map_home_harness.dart';

// The home lives in the tabs' shell, above its bottom bar: the snackbar's
// lift is a fraction of the home's own height, not of the screen's.

/// A shell like the app's: the home above a bottom bar.
Widget _shell(Widget home) => Scaffold(
  body: home,
  bottomNavigationBar: NavigationBar(
    destinations: const [
      NavigationDestination(icon: Icon(Icons.route), label: 'Rota'),
      NavigationDestination(icon: Icon(Icons.flag), label: 'Contestações'),
    ],
  ),
);

void main() {
  testWidgets('the_snackbar_lift_follows_the_height_of_the_home_in_the_shell', (
    tester,
  ) async {
    final presence = FakeLocationPresence(sharing: true);
    addTearDown(presence.dispose);
    await pumpHomeWithSheet(
      tester,
      homeWith(
        repositoryWith(routeWith(stops: [stopIn(id: 's1')])),
        // No GPS: "Minha posição" says so, and that is the snackbar here.
        locationService: FailingLocationService(),
        locationPresence: presence,
        inShell: _shell,
      ),
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    final home = tester.getRect(find.byType(MapHomeScreen));
    // The SnackBar widget includes its margin: measure the card itself.
    final snack = tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(find.text(AppStrings.routeLocationUnavailable), findsOneWidget);
    // Just above the sheet's half line (plus 8dp of air), measured from the
    // bottom of the home, which is the top of the bar.
    expect(snack.bottom, closeTo(home.bottom - home.height * 0.5 - 8, 1));
  });
}
