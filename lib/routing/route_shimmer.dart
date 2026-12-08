import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:route_monitor/routing/campus_map.dart';
import 'package:route_monitor/routing/campus_map_layers.dart';
import 'package:route_monitor/routing/path_progress.dart';
import 'package:route_monitor/routing/route_reveal.dart';
import 'package:route_monitor/ui/app_theme.dart';
import 'package:route_monitor/ui/motion.dart';

/// Whether the route shimmer runs. On in the app; widget tests turn it off,
/// because a looping animation never lets `pumpAndSettle` return.
///
///     routeShimmerProvider.overrideWithValue(false)
final routeShimmerProvider = Provider<bool>((ref) => true);

/// A glint that runs along the way to the next stop, from the worker to the
/// stop, and rests before running again: it shows which way to walk at a
/// glance, in the sun, without reading the line.
///
/// This is the app's one looping animation, and it is held to the
/// DESIGN.md motion rules: it runs only while a street path to the next stop
/// is on screen (never on a dashed approximation, which is not a real way),
/// waits for the path to finish drawing itself, stops under reduced motion,
/// and pauses with its tab — the branch container turns tickers off.
///
///     RouteShimmer(data: data, palette: p) // inside the map's children
class RouteShimmer extends StatefulWidget {
  const RouteShimmer({required this.data, required this.palette, super.key});

  final RouteMapData data;
  final FieldPalette palette;

  @override
  State<RouteShimmer> createState() => _RouteShimmerState();
}

class _RouteShimmerState extends State<RouteShimmer>
    with SingleTickerProviderStateMixin {
  /// One run along the path, then a rest, so the line is not always busy.
  static const Duration _sweep = Duration(milliseconds: 1400);
  static const Duration _cycle = Duration(milliseconds: 2400);

  /// How long the glint is, on the ground; shorter paths get a shorter one.
  static const double _glintMeters = 45;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _cycle,
  );

  Timer? _wait;
  bool _started = false;

  /// The path being shimmered, by where it ends: the same road to the same
  /// stop keeps its rhythm when it is only refetched from the worker's new
  /// spot.
  String? _pathId;
  double _pathLength = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _follow();
  }

  @override
  void didUpdateWidget(RouteShimmer old) {
    super.didUpdateWidget(old);
    _follow();
  }

  /// The way to the next stop: a real street path, not a straight guess.
  RouteMapLeg? get _path {
    for (final leg in widget.data.drawnLegs) {
      if (leg.kind == LegKind.next && !leg.approximate && !leg.walk) return leg;
    }
    return null;
  }

  void _follow() {
    final leg = _path;
    final id = leg == null || leg.points.isEmpty ? null : '${leg.points.last}';
    _pathLength = leg == null ? 0 : pathLengthM(leg.points);
    if (id == _pathId) return;
    _pathId = id;
    _wait?.cancel();
    _controller.stop();
    if (id == null || reducedMotion(context)) return;
    _wait = Timer(kRouteRevealDuration, () {
      if (mounted) unawaited(_controller.repeat());
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final glint = _glint();
      if (glint == null) return const SizedBox.shrink();
      return PolylineLayer(polylines: [glint]);
    },
  );

  /// The glint now, or null while it rests (or nothing is shimmering).
  Polyline<Object>? _glint() {
    final leg = _path;
    if (leg == null || !_controller.isAnimating || _pathLength <= 0) {
      return null;
    }
    final run =
        _controller.value * _cycle.inMilliseconds / _sweep.inMilliseconds;
    if (run >= 1) return null;
    final length = (_glintMeters / _pathLength).clamp(0.08, 0.5);
    // Enters at the start and leaves past the end, so it never pops in.
    final head = Curves.easeInOut.transform(run) * (1 + length);
    final tail = head - length;
    if (tail >= 1) return null;
    return Polyline(
      points: pathBetween(leg.points, tail, head),
      // The whole width of the route line, read from the line itself so the
      // two never drift apart: the glint is the route lit up, not a thread.
      strokeWidth: legPolyline(leg, widget.palette).strokeWidth,
      gradientColors: [
        widget.palette.white.withValues(alpha: 0),
        widget.palette.white.withValues(alpha: 0.85),
        widget.palette.white.withValues(alpha: 0),
      ],
    );
  }
}
