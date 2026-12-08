import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/campus_map_layers.dart';
import 'package:route_monitor/routing/path_progress.dart';
import 'package:route_monitor/ui/app_theme.dart';
import 'package:route_monitor/ui/motion.dart';

/// How long a path takes to draw itself out; the shimmer waits for it.
const Duration kRouteRevealDuration = Duration(milliseconds: 576);

/// The map's polylines, each street path drawn out from its start the first
/// time it appears (the day opening, a new batch, a new next stop) and still
/// afterwards. A path that merely moves — the live first leg refetched from
/// the worker's new spot — is not drawn again: it is the same road to the
/// same stop.
///
///     RevealingPolylines(data: data, palette: p)
class RevealingPolylines extends StatefulWidget {
  const RevealingPolylines({
    required this.data,
    required this.palette,
    super.key,
  });

  final RouteMapData data;
  final FieldPalette palette;

  @override
  State<RevealingPolylines> createState() => _RevealingPolylinesState();
}

class _RevealingPolylinesState extends State<RevealingPolylines>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: kRouteRevealDuration,
    value: 1,
  );

  /// Every path already drawn at least once, by [_idOf].
  final Set<String> _seen = {};

  /// The paths being drawn now.
  Set<String> _drawing = const {};

  bool _started = false;

  /// Not initState: reduced motion is read from MediaQuery, and the first
  /// paths must draw out before the first frame shows them whole.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _noteNew(widget.data);
  }

  @override
  void didUpdateWidget(RevealingPolylines old) {
    super.didUpdateWidget(old);
    _noteNew(widget.data);
  }

  /// A path is the same road while it reaches the same stop: its far end.
  static String _idOf(String role, RouteMapLeg leg) =>
      leg.points.isEmpty ? role : '$role:${leg.points.last}';

  /// The paths on screen that draw themselves: the walks are too short to.
  Map<String, RouteMapLeg> _revealable(RouteMapData data) => {
    for (final leg in data.drawnLegs)
      if (!leg.walk) _idOf(_roleOf(data, leg), leg): leg,
  };

  static String _roleOf(RouteMapData data, RouteMapLeg leg) =>
      identical(leg, data.approach) ? 'approach' : 'leg';

  void _noteNew(RouteMapData data) {
    final fresh = _revealable(data).keys.toSet().difference(_seen);
    if (fresh.isEmpty) return;
    _seen.addAll(fresh);
    if (reducedMotion(context)) return;
    _drawing = fresh;
    unawaited(_controller.forward(from: 0));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final t = Curves.easeInOutCubic.transform(_controller.value);
      return PolylineLayer(
        polylines: [
          for (final leg in widget.data.drawnLegs)
            legPolyline(_partial(leg, t), widget.palette),
        ],
      );
    },
  );

  RouteMapLeg _partial(RouteMapLeg leg, double t) {
    if (t >= 1 || !_isDrawing(leg)) return leg;
    return RouteMapLeg(
      points: truncatePath(leg.points, t),
      approximate: leg.approximate,
      kind: leg.kind,
      destinationDone: leg.destinationDone,
      walk: leg.walk,
    );
  }

  bool _isDrawing(RouteMapLeg leg) {
    if (leg.walk) return false;
    return _drawing.contains(_idOf(_roleOf(widget.data, leg), leg));
  }
}
