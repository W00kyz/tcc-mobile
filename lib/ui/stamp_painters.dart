import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:route_monitor/ui/app_theme.dart';

const int _ringPoints = 24;
const double _ringJitter = 0.04;

/// Deterministic pseudo-random jitter in [-1, 1] for point [i] of [seed].
double _jitter(int seed, int i) {
  final v = math.sin(seed * 12.9898 + i * 78.233) * 43758.5453;
  return (v - v.floorToDouble()) * 2 - 1;
}

int seedOf(String stopId) => stopId.codeUnits.fold(7, (a, b) => a * 31 + b);

/// The inked stamp: irregular ring, 13% fill and a mark. Moss with a check
/// for a done task; brick with a cross when [impossible].
class StampPainter extends CustomPainter {
  StampPainter({
    required this.seed,
    required this.palette,
    this.ink = 1,
    this.showCheck = true,
    this.impossible = false,
    this.tint,
    this.wash = 0.13,
  });

  final int seed;
  final FieldPalette palette;

  /// False for a stamp that carries its own mark in the middle (an
  /// achievement's number).
  final bool showCheck;

  /// A task the worker could not do: brick ink and a cross, never moss.
  final bool impossible;

  /// The ink this stamp is printed in: [tint] when given (a reward stamp's
  /// gold), else moss, or brick when [impossible].
  final Color? tint;

  /// How much of the ring's inside is washed with the ink, 0..1 at full ink.
  final double wash;

  Color get color => tint ?? (impossible ? palette.brick : palette.moss);

  /// 0..1, how far the ink has spread.
  final double ink;

  Path ringPath(Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final pts = [
      for (var i = 0; i < _ringPoints; i++)
        c +
            Offset.fromDirection(
              2 * math.pi * i / _ringPoints,
              r * (1 + _ringJitter * _jitter(seed, i)),
            ),
    ];
    final path = Path()
      ..moveTo((pts.last.dx + pts[0].dx) / 2, (pts.last.dy + pts[0].dy) / 2);
    for (var i = 0; i < pts.length; i++) {
      final n = pts[(i + 1) % pts.length];
      path.quadraticBezierTo(
        pts[i].dx,
        pts[i].dy,
        (pts[i].dx + n.dx) / 2,
        (pts[i].dy + n.dy) / 2,
      );
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ring = ringPath(size);
    canvas
      ..drawPath(
        ring,
        Paint()..color = color.withValues(alpha: wash * ink),
      )
      ..drawPath(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 + 1.5 * (1 - ink)
          ..color = color.withValues(alpha: 0.4 + 0.6 * ink),
      );
    if (showCheck) _paintMark(canvas, size);
  }

  void _paintMark(Canvas canvas, Size size) {
    final w = size.width;
    canvas.drawPath(
      impossible ? _crossPath(w) : _checkPath(w),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  Path _checkPath(double w) => Path()
    ..moveTo(w * 0.34, w * 0.34)
    ..lineTo(w * 0.43, w * 0.43)
    ..lineTo(w * 0.62, w * 0.24);

  Path _crossPath(double w) => Path()
    ..moveTo(w * 0.34, w * 0.34)
    ..lineTo(w * 0.66, w * 0.66)
    ..moveTo(w * 0.66, w * 0.34)
    ..lineTo(w * 0.34, w * 0.66);

  @override
  bool shouldRepaint(StampPainter old) =>
      old.seed != seed ||
      old.ink != ink ||
      old.showCheck != showCheck ||
      old.impossible != impossible ||
      old.tint != tint ||
      old.wash != wash;
}

/// The ring of ink that spreads out of a stamp as it lands: 1.0 to 1.35 of
/// the stamp's radius, 35% to 0 opacity, as [progress] runs 0..1.
class InkRingPainter extends CustomPainter {
  InkRingPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (size.shortestSide / 2 - 2) * (1 + 0.35 * progress);
    canvas.drawCircle(
      size.center(Offset.zero),
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color.withValues(alpha: 0.35 * (1 - progress)),
    );
  }

  @override
  bool shouldRepaint(InkRingPainter old) =>
      old.progress != progress || old.color != color;
}

/// `locked`: an achievement not earned yet — dashed like `next`, but in the
/// quiet rule colour.
enum RingKind { pending, next, inProgress, released, locked }

/// Rings of the non-done states: plain, dashed, dashed with a dot, struck.
class RingPainter extends CustomPainter {
  RingPainter({required this.kind, required this.palette, this.color});

  final RingKind kind;
  final FieldPalette palette;

  /// The dashed ring's colour: brand by default; a pin's ring is gold, being
  /// drawn on a brand-coloured head.
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final dashed = kind != RingKind.pending && kind != RingKind.released;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dashed ? 2 : 1.5
      ..color = dashed && kind != RingKind.locked
          ? (color ?? palette.brand)
          : palette.rule;
    if (dashed) {
      _dashedCircle(canvas, c, r, paint);
    } else {
      canvas.drawCircle(c, r, paint);
    }
    if (kind == RingKind.inProgress) {
      canvas.drawCircle(c, r * 0.22, Paint()..color = color ?? palette.brand);
    }
    if (kind == RingKind.released) _strike(canvas, c, r);
  }

  void _dashedCircle(Canvas canvas, Offset c, double r, Paint paint) {
    const dashes = 18;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        i * sweep,
        sweep * 0.55,
        false,
        paint,
      );
    }
  }

  void _strike(Canvas canvas, Offset c, double r) {
    final d = r * math.sqrt1_2;
    canvas.drawLine(
      c + Offset(-d, d),
      c + Offset(d, -d),
      Paint()
        ..strokeWidth = 1.5
        ..color = palette.muted,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) => old.kind != kind;
}
