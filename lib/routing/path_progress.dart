import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

// How far along a street path the worker already is. The live first leg is
// fetched at most every 15 s / 25 m, so between two answers the worker walks
// on past the start of the path they were given; cutting that stretch off
// keeps the line starting under the dot instead of reaching back for it.

/// Farther than this from the path the worker is not on it (they left it, or
/// have not reached it yet): nothing is cut and the dashed walk bridges them.
const double _onPathM = 30;

const double _metersPerDegLat = 110540;
const double _metersPerDegLng = 111320;

/// [path] from the point closest to [position] onward, or [path] itself
/// (same instance) when the worker is not on it or has not moved along it.
///
///     final ahead = trimToProgress(approach.points, workerPosition);
List<LatLng> trimToProgress(List<LatLng> path, LatLng position) {
  if (path.length < 2) return path;
  final best = _closestOnPath(path, position);
  if (best.distanceM > _onPathM) return path;
  if (best.segment == 0 && best.along == 0) return path;
  return [best.point, ...path.skip(best.segment + 1)];
}

class _Closest {
  const _Closest(this.segment, this.along, this.point, this.distanceM);

  final int segment;
  final double along;
  final LatLng point;
  final double distanceM;
}

_Closest _closestOnPath(List<LatLng> path, LatLng position) {
  var best = _onSegment(path, 0, position);
  for (var i = 1; i < path.length - 1; i++) {
    final candidate = _onSegment(path, i, position);
    // Strictly closer: on a tie (a path that doubles back) the earlier
    // stretch wins, so the cut never skips a part still to be walked.
    if (candidate.distanceM < best.distanceM) best = candidate;
  }
  return best;
}

_Closest _onSegment(List<LatLng> path, int i, LatLng position) {
  final a = path[i];
  final b = path[i + 1];
  final cosLat = math.cos(a.latitudeInRad);
  final bx = (b.longitude - a.longitude) * _metersPerDegLng * cosLat;
  final by = (b.latitude - a.latitude) * _metersPerDegLat;
  final px = (position.longitude - a.longitude) * _metersPerDegLng * cosLat;
  final py = (position.latitude - a.latitude) * _metersPerDegLat;
  final lengthSq = bx * bx + by * by;
  final t = lengthSq == 0
      ? 0.0
      : ((px * bx + py * by) / lengthSq).clamp(0.0, 1.0);
  final dx = px - t * bx;
  final dy = py - t * by;
  return _Closest(
    i,
    t,
    LatLng(
      a.latitude + t * (b.latitude - a.latitude),
      a.longitude + t * (b.longitude - a.longitude),
    ),
    math.sqrt(dx * dx + dy * dy),
  );
}

/// The first [fraction] (0 to 1) of [path] by length, its end interpolated
/// inside the segment it lands in: what a line looks like part way through
/// being drawn. The whole [path] (same instance) at 1 or more.
///
///     truncatePath(approach.points, 0.5); // the half nearest the worker
List<LatLng> truncatePath(List<LatLng> path, double fraction) {
  if (fraction >= 1 || path.length < 2) return path;
  return pathBetween(path, 0, fraction);
}

/// The stretch of [path] from [from] to [to] (fractions of its length, 0 to
/// 1, [to] at least [from]), both ends interpolated inside their segments.
/// Always two points or more: a stretch of no length is its point twice.
///
///     pathBetween(approach.points, 0.4, 0.5); // a tenth of the way, mid-way
List<LatLng> pathBetween(List<LatLng> path, double from, double to) {
  if (path.length < 2) return path;
  final lengths = _segmentLengths(path);
  final total = lengths.fold<double>(0, (a, b) => a + b);
  final start = _pointAt(path, lengths, total * from.clamp(0.0, 1.0));
  final end = _pointAt(path, lengths, total * to.clamp(0.0, 1.0));
  final ahead = total * from.clamp(0.0, 1.0);
  final behind = total * to.clamp(0.0, 1.0);
  final inside = <LatLng>[];
  var walked = 0.0;
  for (var i = 1; i < path.length; i++) {
    walked += lengths[i - 1];
    if (walked > ahead && walked < behind) inside.add(path[i]);
  }
  return [start, ...inside, end];
}

/// The length of [path] in metres.
///
///     pathLengthM(approach.points); // 312.4
double pathLengthM(List<LatLng> path) =>
    _segmentLengths(path).fold<double>(0, (a, b) => a + b);

List<double> _segmentLengths(List<LatLng> path) {
  const distance = Distance();
  return [
    for (var i = 0; i < path.length - 1; i++) distance(path[i], path[i + 1]),
  ];
}

/// The point [along] metres from the start of [path].
LatLng _pointAt(List<LatLng> path, List<double> lengths, double along) {
  var left = along;
  for (var i = 0; i < lengths.length; i++) {
    if (left > lengths[i]) {
      left -= lengths[i];
      continue;
    }
    final t = lengths[i] == 0 ? 0.0 : left / lengths[i];
    return LatLng(
      path[i].latitude + t * (path[i + 1].latitude - path[i].latitude),
      path[i].longitude + t * (path[i + 1].longitude - path[i].longitude),
    );
  }
  return path.last;
}
