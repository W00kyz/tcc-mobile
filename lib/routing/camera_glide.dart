import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter_map/flutter_map.dart' show MapController;
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/ui/motion.dart';

/// Moves the map camera to a point with a short glide instead of a jump, so
/// a pin tap or "Minha posição" reads as the map travelling there. The zoom
/// is left alone: only the centre moves.
///
///     final glide = CameraGlide(controller, vsync: this);
///     glide.centerOn(building.position, reduced: reducedMotion(context));
class CameraGlide {
  CameraGlide(this._map, {required TickerProvider vsync})
    : _controller = AnimationController(vsync: vsync, duration: kMotionMedium);

  final MapController _map;
  final AnimationController _controller;

  /// A hop this short is not worth animating.
  static const double _minTravelDeg = 1e-6;

  /// Glides the camera centre to [target]; at once when [reduced], or when
  /// there is nowhere to go.
  void centerOn(LatLng target, {required bool reduced}) {
    final from = _map.camera.center;
    final dLat = target.latitude - from.latitude;
    final dLng = target.longitude - from.longitude;
    _controller.stop();
    if (reduced || dLat.abs() + dLng.abs() < _minTravelDeg) {
      _map.move(target, _map.camera.zoom);
      return;
    }
    final curved = CurvedAnimation(parent: _controller, curve: kMotionCurve);
    var lastSet = from;
    void step() {
      // WARNING: the camera is not ours alone. If it is not where the last
      // step left it, a finger or a re-fit moved it; the glide gives way
      // instead of dragging it back to a stale target.
      if (!_isNear(_map.camera.center, lastSet)) {
        _controller.stop();
        return;
      }
      final t = curved.value;
      lastSet = LatLng(from.latitude + dLat * t, from.longitude + dLng * t);
      _map.move(lastSet, _map.camera.zoom);
    }

    final old = _listener;
    if (old != null) _controller.removeListener(old);
    _controller.addListener(_listener = step);
    unawaited(_controller.forward(from: 0));
  }

  static bool _isNear(LatLng a, LatLng b) =>
      (a.latitude - b.latitude).abs() < _minTravelDeg &&
      (a.longitude - b.longitude).abs() < _minTravelDeg;

  /// The step of the glide in flight, so a new one replaces it.
  VoidCallback? _listener;

  void dispose() => _controller.dispose();
}
