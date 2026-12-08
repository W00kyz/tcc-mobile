import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/path_progress.dart';

// An L: 111 m north along a meridian, then about 110 m east.
const _a = LatLng(-7.2100, -35.9100);
const _corner = LatLng(-7.2090, -35.9100);
const _b = LatLng(-7.2090, -35.9090);
const List<LatLng> _path = [_a, _corner, _b];

void main() {
  group('trimToProgress', () {
    test('at the start nothing is cut, and it is the same list', () {
      expect(identical(trimToProgress(_path, _a), _path), isTrue);
    });

    test('part way along a segment starts at the projected point', () {
      const onTheLine = LatLng(-7.2095, -35.9100);

      final ahead = trimToProgress(_path, onTheLine);

      expect(ahead.first.latitude, closeTo(-7.2095, 1e-6));
      expect(ahead.skip(1), [_corner, _b]);
    });

    test('a few metres off the line still counts as on it', () {
      const besideIt = LatLng(-7.2095, -35.90995); // ~5 m east

      final ahead = trimToProgress(_path, besideIt);

      expect(ahead.first.latitude, closeTo(-7.2095, 1e-5));
      expect(ahead.first.longitude, closeTo(-35.9100, 1e-9));
    });

    test('past the corner drops the first segment', () {
      const afterCorner = LatLng(-7.2090, -35.9095);

      final ahead = trimToProgress(_path, afterCorner);

      expect(ahead, hasLength(2));
      expect(ahead.last, _b);
    });

    test('far from the path nothing is cut', () {
      const away = LatLng(-7.2095, -35.9200);

      expect(identical(trimToProgress(_path, away), _path), isTrue);
    });

    test('at the end the path collapses onto the destination', () {
      final ahead = trimToProgress(_path, _b);

      expect(ahead.first, _b);
      expect(ahead.last, _b);
    });

    test('a path with fewer than two points is returned as is', () {
      const single = [_a];

      expect(identical(trimToProgress(single, _a), single), isTrue);
    });
  });

  group('truncatePath', () {
    test('at 1 the path itself, at 0 only its start', () {
      expect(identical(truncatePath(_path, 1), _path), isTrue);
      expect(truncatePath(_path, 0), [_a, _a]);
    });

    test('a quarter ends part way up the first segment', () {
      final shown = truncatePath(_path, 0.25);

      expect(shown, hasLength(2));
      expect(shown.first, _a);
      // The first leg is about half the path, so a quarter is half of it.
      expect(shown.last.latitude, closeTo(-7.2095, 2e-4));
      expect(shown.last.longitude, _a.longitude);
    });

    test('three quarters keeps the corner and ends on the second leg', () {
      final shown = truncatePath(_path, 0.75);

      expect(shown, hasLength(3));
      expect(shown[1], _corner);
      expect(shown.last.latitude, _b.latitude);
      expect(shown.last.longitude, greaterThan(_corner.longitude));
      expect(shown.last.longitude, lessThan(_b.longitude));
    });
  });

  group('pathBetween', () {
    test('a stretch inside one segment has just its two ends', () {
      final stretch = pathBetween(_path, 0.1, 0.3);

      expect(stretch, hasLength(2));
      expect(stretch.first.latitude, greaterThan(_a.latitude));
      expect(stretch.last.latitude, greaterThan(stretch.first.latitude));
      expect(stretch.last.latitude, lessThan(_corner.latitude));
    });

    test('a stretch across the corner keeps the corner', () {
      final stretch = pathBetween(_path, 0.3, 0.7);

      expect(stretch, hasLength(3));
      expect(stretch[1], _corner);
      expect(stretch.last.latitude, _b.latitude);
    });

    test('from 0 to 1 is the whole path', () {
      expect(pathBetween(_path, 0, 1), _path);
    });

    test('out-of-range fractions are held to the path ends', () {
      final stretch = pathBetween(_path, -1, 2);

      expect(stretch.first, _a);
      expect(stretch.last, _b);
    });

    test('no length is a point twice', () {
      final stretch = pathBetween(_path, 0.5, 0.5);

      expect(stretch, hasLength(2));
      expect(stretch.first, stretch.last);
    });
  });

  test('pathLengthM adds the segments: about 110 m north, 110 m east', () {
    expect(pathLengthM(_path), closeTo(221, 6));
    expect(pathLengthM(const [_a]), 0);
  });
}
