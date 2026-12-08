import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/execution/geo_distance.dart';

void main() {
  group('haversineMeters', () {
    test('is zero for the same point', () {
      expect(haversineMeters(-7.21, -35.90, -7.21, -35.90), closeTo(0, 1e-6));
    });

    test('matches the backend fixture within one percent', () {
      // backend/tests/domain/execution/test_geo.py — ~111.3 m per 0.001 deg
      // of latitude near the equator.
      final d = haversineMeters(-7.2100, -35.9000, -7.2110, -35.9000);
      expect(d, closeTo(111.3, 111.3 * 0.01));
    });

    test('is symmetric', () {
      final a = haversineMeters(-7.21, -35.90, -7.22, -35.91);
      final b = haversineMeters(-7.22, -35.91, -7.21, -35.90);
      expect(a, closeTo(b, 1e-9));
    });
  });
}
