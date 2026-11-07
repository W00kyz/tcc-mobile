import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/routing/home_top_bar.dart';

import '../support/fake_route_repository.dart';
import '../support/personal_data_fixture.dart';
import 'map_home_harness.dart';

// The pill over the map before there is a route to read the worker from:
// the profile ("Meus dados") fills it, and offline it stays as it was.

Finder _inTopBar(Finder finder) =>
    find.descendant(of: find.byType(HomeTopBar), matching: finder);

void main() {
  testWidgets('with no route the bar shows the worker name and company', (
    tester,
  ) async {
    await pumpHome(
      tester,
      homeWith(
        FakeRouteRepository(myDayWith(null)),
        personalData: personalDataWith(),
      ),
    );

    expect(_inTopBar(find.text('Ana da Silva')), findsOneWidget);
    expect(_inTopBar(find.text('Limpa Tudo')), findsOneWidget);
    // The avatar carries the initial instead of the generic person icon.
    expect(_inTopBar(find.text('A')), findsOneWidget);
    expect(_inTopBar(find.byIcon(Icons.person_outline)), findsNothing);
  });

  testWidgets('with no profile loaded the bar keeps the generic avatar', (
    tester,
  ) async {
    await pumpHome(tester, homeWith(FakeRouteRepository(myDayWith(null))));

    expect(_inTopBar(find.text('Ana da Silva')), findsNothing);
    expect(_inTopBar(find.byIcon(Icons.person_outline)), findsOneWidget);
  });

  testWidgets('an account with no field-worker record shows no name', (
    tester,
  ) async {
    await pumpHome(
      tester,
      homeWith(
        FakeRouteRepository(myDayWith(null)),
        personalData: personalDataWith(fieldWorker: null),
      ),
    );

    expect(_inTopBar(find.byIcon(Icons.person_outline)), findsOneWidget);
  });

  testWidgets('with a route the bar keeps the route header', (tester) async {
    await pumpHome(
      tester,
      homeWith(
        FakeRouteRepository(myDayWith(routeWith(stops: [stopWith(id: 's1')]))),
        personalData: personalDataWith(),
      ),
    );

    expect(_inTopBar(find.text('João')), findsOneWidget);
    expect(_inTopBar(find.text('Limpa Tudo')), findsNothing);
  });
}
