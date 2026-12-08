import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/camera_glide.dart';

const _start = LatLng(-7.2100, -35.9100);
const _target = LatLng(-7.2200, -35.9200);

void main() {
  late MapController map;
  late CameraGlide glide;

  setUp(() => map = MapController());

  tearDown(() {
    glide.dispose();
    map.dispose();
  });

  Future<void> pumpMap(WidgetTester tester) async {
    glide = CameraGlide(map, vsync: tester);
    await tester.pumpWidget(
      MaterialApp(
        home: FlutterMap(
          mapController: map,
          options: const MapOptions(initialCenter: _start, initialZoom: 17),
          children: const [],
        ),
      ),
    );
  }

  testWidgets('glides to the target, keeping the zoom', (tester) async {
    await pumpMap(tester);

    glide.centerOn(_target, reduced: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final midway = map.camera.center;
    expect(midway.latitude, lessThan(_start.latitude));
    expect(midway.latitude, greaterThan(_target.latitude));

    await tester.pumpAndSettle();
    expect(map.camera.center.latitude, closeTo(_target.latitude, 1e-9));
    expect(map.camera.center.longitude, closeTo(_target.longitude, 1e-9));
    expect(map.camera.zoom, 17);
  });

  testWidgets('reduced motion jumps at once', (tester) async {
    await pumpMap(tester);

    glide.centerOn(_target, reduced: true);

    expect(map.camera.center.latitude, closeTo(_target.latitude, 1e-9));
  });

  testWidgets('gives way when something else moves the camera', (tester) async {
    await pumpMap(tester);
    glide.centerOn(_target, reduced: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    const elsewhere = LatLng(-7.2300, -35.9300);
    map.move(elsewhere, 17);
    await tester.pumpAndSettle();

    expect(map.camera.center.latitude, closeTo(elsewhere.latitude, 1e-9));
  });
}
