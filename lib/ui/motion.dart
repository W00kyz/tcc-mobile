import 'dart:async';

import 'package:flutter/material.dart';

// The app's shared motion: the durations and curves every screen takes, and
// the one enter transition lists, pins and cards share. Honours reduced
// motion in one place — under it nothing here animates, it just swaps.

/// A state change in place: a pin dimming, a button appearing.
const Duration kMotionFast = Duration(milliseconds: 150);

/// Something moving a short distance: the sheet, a tab, a camera nudge.
const Duration kMotionMedium = Duration(milliseconds: 260);

/// Something arriving: a list row, a pin, the route being drawn.
const Duration kMotionEnter = Duration(milliseconds: 360);

/// Leaves quickly and settles softly, so a thing arrives without lingering.
const Curve kMotionCurve = Curves.easeOutCubic;

/// The few rows that stagger: past this a long list would take seconds.
const int _maxStaggered = 8;
const Duration _staggerStep = Duration(milliseconds: 45);

/// Whether the system asks for no animation (Android's "remove animations").
///
///     if (reducedMotion(context)) return child;
bool reducedMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [normal], or zero under reduced motion.
///
///     AnimatedOpacity(duration: motionDuration(context, kMotionFast), ...)
Duration motionDuration(BuildContext context, Duration normal) =>
    reducedMotion(context) ? Duration.zero : normal;

/// Fades [child] in as it first appears, sliding up [rise] logical pixels and
/// growing from [scaleFrom]; plays once, on mount. [index] staggers a row in
/// a list behind the ones above it (capped, so a long list stays quick).
///
/// The delay is part of the one animation (an interval), never a timer, so a
/// widget test settles with `pumpAndSettle`.
///
///     EnterTransition(index: i, child: tile)
///     EnterTransition(scaleFrom: 0.6, rise: 0, child: pin)
class EnterTransition extends StatefulWidget {
  const EnterTransition({
    required this.child,
    this.index = 0,
    this.rise = 12,
    this.scaleFrom = 1,
    this.curve = kMotionCurve,
    this.alignment = Alignment.center,
    super.key,
  });

  final Widget child;
  final int index;
  final double rise;
  final double scaleFrom;
  final Curve curve;

  /// Where a [scaleFrom] growth is anchored: a pin grows from its tip.
  final Alignment alignment;

  @override
  State<EnterTransition> createState() => _EnterTransitionState();
}

class _EnterTransitionState extends State<EnterTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Duration _delay;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final steps = widget.index.clamp(0, _maxStaggered);
    _delay = _staggerStep * steps;
    _controller = AnimationController(
      vsync: this,
      duration: kMotionEnter + _delay,
      value: 1,
    );
  }

  /// MediaQuery is readable here and this runs before the first build, so
  /// the child never shows its final frame before it enters.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reducedMotion(context)) return;
    unawaited(_controller.forward(from: 0));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final begin = _delay.inMilliseconds / _controller.duration!.inMilliseconds;
    final progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1, curve: widget.curve),
    );
    return AnimatedBuilder(
      animation: progress,
      child: widget.child,
      builder: (context, child) {
        final t = progress.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.rise * (1 - t)),
            child: Transform.scale(
              scale: widget.scaleFrom + (1 - widget.scaleFrom) * t,
              alignment: widget.alignment,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Crossfades between [child]s as their keys change, never resizing the
/// parent: the outgoing and incoming ones fill the same box.
///
///     FillCrossfade(child: KeyedSubtree(key: ValueKey(state), child: view))
class FillCrossfade extends StatelessWidget {
  const FillCrossfade({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionDuration(context, kMotionMedium),
    switchInCurve: kMotionCurve,
    switchOutCurve: Curves.easeIn,
    layoutBuilder: (current, previous) => Stack(
      fit: StackFit.expand,
      children: [...previous, ?current],
    ),
    child: child,
  );
}
