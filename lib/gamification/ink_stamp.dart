import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:route_monitor/ui/app_theme.dart';
import 'package:route_monitor/ui/stamp_painters.dart';

/// A free-standing stamp (moss, or gold as a [reward]) without a slot's
/// hour, with [mark] (a check by default) in the middle, tilted by [tiltDeg].
/// For the streak and the achievements (redesign §6.8).
///
///     InkStamp(size: 64, seed: 3, tiltDeg: -6, mark: Text('5'))
class InkStamp extends StatelessWidget {
  const InkStamp({
    required this.size,
    required this.seed,
    this.tiltDeg = 0,
    this.mark,
    this.reward = false,
    super.key,
  });

  final double size;
  final int seed;
  final double tiltDeg;
  final Widget? mark;

  /// A reward (a streak, an achievement): gold ink, washed in gold like a
  /// coin, its mark in ink so it reads on the gold.
  final bool reward;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<FieldPalette>() ?? FieldPalette.light;
    return Transform.rotate(
      angle: tiltDeg * math.pi / 180,
      child: CustomPaint(
        painter: StampPainter(
          seed: seed,
          palette: p,
          showCheck: false,
          tint: reward ? p.gold : null,
          wash: reward ? 0.55 : 0.13,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child:
                mark ??
                Icon(
                  Icons.check,
                  size: size * 0.5,
                  color: reward ? p.ink : p.moss,
                ),
          ),
        ),
      ),
    );
  }
}
