import 'dart:math' as math;

/// Earth radius in metres — same constant as
/// `backend/app/domain/execution/geo.py` (`_EARTH_RADIUS_M`).
const _earthRadiusM = 6371000.0;

/// Haversine distance in metres between two `(lat, lng)` points. Ported
/// verbatim from `backend/app/domain/execution/geo.py` (`haversine_meters`)
/// so client-side distances match the server's spatial check.
/// `haversineMeters(-7.21, -35.90, -7.21, -35.90) == 0.0`.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  final phi1 = _radians(lat1);
  final phi2 = _radians(lat2);
  final dPhi = _radians(lat2 - lat1);
  final dLambda = _radians(lng2 - lng1);
  final sinPhi = math.sin(dPhi / 2);
  final sinLambda = math.sin(dLambda / 2);
  final a =
      sinPhi * sinPhi + math.cos(phi1) * math.cos(phi2) * sinLambda * sinLambda;
  return 2 * _earthRadiusM * math.asin(math.sqrt(a));
}

double _radians(double degrees) => degrees * math.pi / 180.0;
