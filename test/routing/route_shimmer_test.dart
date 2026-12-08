import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/campus_map_layers.dart';
import 'package:route_monitor/routing/route_reveal.dart';
import 'package:route_monitor/routing/route_shimmer.dart';
import 'package:route_monitor/ui/app_theme.dart';

const _from = LatLng(-7.2140, -35.9100);
const _to = LatLng(-7.2160, -35.9120);

RouteMapLeg _street({bool approximate = false}) => RouteMapLeg(
  points: [_from, LatLng(_from.latitude, _to.longitude), _to],
  approximate: approximate,
  kind: LegKind.next,
);

RouteMapData _dataWith(RouteMapLeg approach) =>
    RouteMapData(stops: const [], legs: const [], approach: approach);

Widget _host(RouteMapData data, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: FlutterMap(
      options: const MapOptions(initialCenter: _from, initialZoom: 16),
      children: [RouteShimmer(data: data, palette: FieldPalette.light)],
    ),
  ),
);

/// The glint's polyline, or null while it rests.
Polyline<Object>? _glint(WidgetTester tester) {
  final layers = find.byType(PolylineLayer);
  if (layers.evaluate().isEmpty) return null;
  return tester.widget<PolylineLayer>(layers).polylines.single;
}

/// Past the path's own draw-in, which the shimmer waits for.
Future<void> _afterReveal(WidgetTester tester) =>
    tester.pump(kRouteRevealDuration + const Duration(milliseconds: 1));

void main() {
  testWidgets('waits for the path to draw itself, then a glint runs along it', (
    tester,
  ) async {
    final leg = _street();
    await tester.pumpWidget(_host(_dataWith(leg)));

    await tester.pump(const Duration(milliseconds: 300));
    expect(_glint(tester), isNull);

    await _afterReveal(tester);
    await tester.pump(const Duration(milliseconds: 500));

    final glint = _glint(tester)!;
    expect(glint.gradientColors, hasLength(3));
    // The whole width of the route line (the next leg is 6 px), not a thread.
    expect(glint.strokeWidth, legPolyline(leg, FieldPalette.light).strokeWidth);
    expect(glint.strokeWidth, 6);
    // It rides the path's own line (the first leg runs west at _from's
    // latitude), nearer the worker than the stop.
    expect(glint.points.first.latitude, _from.latitude);
    expect(glint.points.first.longitude, greaterThan(_to.longitude));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the glint travels toward the stop as the sweep goes on', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_dataWith(_street())));
    await _afterReveal(tester);

    await tester.pump(const Duration(milliseconds: 300));
    final early = _glint(tester)!.points.last;
    await tester.pump(const Duration(milliseconds: 600));
    final later = _glint(tester)!.points.last;

    // The path runs west, then south: the head only ever moves that way.
    expect(later.longitude, lessThanOrEqualTo(early.longitude));
    expect(later.latitude, lessThanOrEqualTo(early.latitude));
    expect(later, isNot(early));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it rests between two runs', (tester) async {
    await tester.pumpWidget(_host(_dataWith(_street())));
    await _afterReveal(tester);

    await tester.pump(const Duration(milliseconds: 1600));

    expect(_glint(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a dashed approximation is not shimmered', (tester) async {
    await tester.pumpWidget(_host(_dataWith(_street(approximate: true))));
    await _afterReveal(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(_glint(tester), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion shows no glint', (tester) async {
    await tester.pumpWidget(_host(_dataWith(_street()), reduce: true));
    await _afterReveal(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(_glint(tester), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the same road refetched from a new spot keeps its rhythm', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_dataWith(_street())));
    await _afterReveal(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_glint(tester), isNotNull);

    final moved = RouteMapLeg(
      points: const [LatLng(-7.2145, -35.9105), LatLng(-7.2145, -35.9120), _to],
      approximate: false,
      kind: LegKind.next,
    );
    await tester.pumpWidget(_host(_dataWith(moved)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(_glint(tester), isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a path to another stop starts over, waiting again', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_dataWith(_street())));
    await _afterReveal(tester);
    await tester.pump(const Duration(milliseconds: 500));

    final next = RouteMapLeg(
      points: const [_to, LatLng(-7.2180, -35.9120), LatLng(-7.2180, -35.9140)],
      approximate: false,
      kind: LegKind.next,
    );
    await tester.pumpWidget(_host(_dataWith(next)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(_glint(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
