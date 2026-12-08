import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/route_reveal.dart';
import 'package:route_monitor/ui/app_theme.dart';

const _stopA = LatLng(-7.2140, -35.9100);
const _stopB = LatLng(-7.2160, -35.9120);
const _stopC = LatLng(-7.2180, -35.9140);

RouteMapLeg _street(LatLng from, LatLng to) => RouteMapLeg(
  points: [from, LatLng(from.latitude, to.longitude), to],
  approximate: false,
  kind: LegKind.next,
);

RouteMapData _dataWith(RouteMapLeg approach) => RouteMapData(
  stops: const [],
  legs: const [],
  approach: approach,
);

Widget _host(RouteMapData data, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: FlutterMap(
      options: const MapOptions(initialCenter: _stopA, initialZoom: 16),
      children: [RevealingPolylines(data: data, palette: FieldPalette.light)],
    ),
  ),
);

List<LatLng> _drawn(WidgetTester tester) => tester
    .widget<PolylineLayer>(find.byType(PolylineLayer))
    .polylines
    .single
    .points;

void main() {
  testWidgets('a new path draws out from its start, then stands whole', (
    tester,
  ) async {
    final leg = _street(_stopA, _stopB);
    await tester.pumpWidget(_host(_dataWith(leg)));

    expect(_drawn(tester), hasLength(2));
    expect(_drawn(tester).last, _stopA);

    await tester.pump(const Duration(milliseconds: 250));
    expect(_drawn(tester).last, isNot(_stopB));

    await tester.pumpAndSettle();
    expect(_drawn(tester), leg.points);
  });

  testWidgets('the same road to the same stop is not drawn again', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_dataWith(_street(_stopA, _stopB))));
    await tester.pumpAndSettle();

    // The worker moved: the path starts elsewhere but still reaches _stopB.
    final moved = _street(const LatLng(-7.2145, -35.9105), _stopB);
    await tester.pumpWidget(_host(_dataWith(moved)));

    expect(_drawn(tester), moved.points);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a path to another stop draws out again', (tester) async {
    await tester.pumpWidget(_host(_dataWith(_street(_stopA, _stopB))));
    await tester.pumpAndSettle();

    final next = _street(_stopB, _stopC);
    await tester.pumpWidget(_host(_dataWith(next)));

    expect(_drawn(tester), hasLength(2));
    await tester.pumpAndSettle();
    expect(_drawn(tester), next.points);
  });

  testWidgets('reduced motion draws the path whole at once', (tester) async {
    final leg = _street(_stopA, _stopB);

    await tester.pumpWidget(_host(_dataWith(leg), reduce: true));

    expect(_drawn(tester), leg.points);
  });
}
