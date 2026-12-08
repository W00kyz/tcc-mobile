import 'package:flutter/material.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/routing/building_card_model.dart';
import 'package:route_monitor/ui/app_theme.dart';
import 'package:route_monitor/ui/motion.dart';
import 'package:route_monitor/ui/stamp_painters.dart';

/// The brief says 14 but also expects "Central de Aulas" (16) whole.
const int _maxLabelChars = 16;
const double _headSize = 40;

/// The needle under the head, down to the point that stands on the building.
const double _needleHeight = 16;

String truncateLabel(String name) => name.length <= _maxLabelChars
    ? name
    : '${name.substring(0, _maxLabelChars - 1)}…';

/// A building on the map, a pushpin whose point stands on
/// the building, with its name above. Pending ones carry their number in
/// route order; finished ones turn grey with a check; the next one wears the
/// dashed ink ring. The map hides the name when zoomed out ([showLabel]
/// false); the pin always stays.
///
///     BuildingPin(building: building, isNext: building == next)
class BuildingPin extends StatelessWidget {
  const BuildingPin({
    required this.building,
    this.selected = false,
    this.dimmed = false,
    this.isNext = false,
    this.showLabel = true,
    super.key,
  });

  final DayBuilding building;
  final bool selected;
  final bool dimmed;

  /// The building holding the next task: its head gets the dashed ring.
  final bool isNext;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<FieldPalette>()!;
    return AnimatedOpacity(
      opacity: dimmed ? 0.45 : 1,
      duration: motionDuration(context, kMotionFast),
      // The name sits above the pin, so the tip stays on the building and
      // neighbouring pins' names do not run into each other sideways.
      child: Semantics(
        label: AppStrings.buildingPinSemantics(
          building.number,
          building.name,
          building.closedTasks,
          building.totalTasks,
        ),
        // One announcement for the whole pin, not its number and name again.
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showLabel) ...[_label(p), const SizedBox(height: 4)],
              _pin(context, p),
            ],
          ),
        ),
      ),
    );
  }

  /// Scales from the tip, so a selected pin grows without leaving its spot.
  Widget _pin(BuildContext context, FieldPalette p) {
    final complete = building.complete;
    return AnimatedScale(
      scale: selected ? 1.15 : 1,
      alignment: Alignment.bottomCenter,
      duration: motionDuration(context, kMotionFast),
      // The body greys as the last task closes, rather than snapping.
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: complete ? 1 : 0),
        duration: motionDuration(context, kMotionFast),
        builder: (context, done, body) => CustomPaint(
          key: const ValueKey('pin-pushpin'),
          size: const Size(_headSize, _headSize + _needleHeight),
          painter: _PushpinPainter(
            lit: _blend(p, done, toward: p.white, mix: 0.22),
            fill: _blend(p, done),
            outline: _blend(p, done, toward: p.ink, mix: 0.4),
            needle: Color.lerp(p.muted, p.ink, 0.5)!,
            shadow: p.ink,
          ),
          child: body,
        ),
        child: SizedBox(
          width: _headSize,
          height: _headSize + _needleHeight,
          child: Column(
            children: [
              SizedBox(height: _headSize, child: _head(context, p, complete)),
            ],
          ),
        ),
      ),
    );
  }

  /// The head's colour between pending (brand) and finished (moss) at
  /// [done] 0..1, then [mix] of the way toward [toward] (white for the
  /// highlight, ink for the outline).
  Color _blend(FieldPalette p, double done, {Color? toward, double mix = 0}) {
    final base = Color.lerp(p.brand, p.moss, done)!;
    return toward == null ? base : Color.lerp(base, toward, mix)!;
  }

  Widget _head(BuildContext context, FieldPalette p, bool complete) {
    final content = complete
        ? Icon(
            Icons.check,
            key: const ValueKey('pin-check'),
            size: 22,
            color: p.white,
          )
        : Text(
            '${building.number}',
            key: const ValueKey('pin-number'),
            style: TextStyle(
              fontFamily: kUiFont,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.white,
            ),
          );
    return CustomPaint(
      painter: isNext && !complete
          ? RingPainter(kind: RingKind.next, palette: p, color: p.gold)
          : null,
      child: Center(
        child: AnimatedSwitcher(
          duration: motionDuration(context, kMotionFast),
          child: content,
        ),
      ),
    );
  }

  Widget _label(FieldPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: p.white,
        border: Border.all(color: p.rule),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        truncateLabel(building.name),
        maxLines: 1,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: p.ink,
        ),
      ),
    );
  }
}

/// The pin's body, drawn as a real pushpin: a round head lit from its upper
/// left like a ball, a thin tapering needle under it and a small shadow on the
/// ground where the point lands. The point is the bottom of the box, so it
/// stands exactly on the building.
class _PushpinPainter extends CustomPainter {
  const _PushpinPainter({
    required this.lit,
    required this.fill,
    required this.outline,
    required this.needle,
    required this.shadow,
  });

  /// The head's highlight and its edge: a gradient from [lit] to [fill].
  final Color lit;
  final Color fill;
  final Color outline;
  final Color needle;
  final Color shadow;

  static const double _needleHalfWidth = 2.2;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final head = Rect.fromCircle(center: Offset(centerX, 20), radius: 20);
    _paintGroundShadow(canvas, Offset(centerX, size.height - 1));
    _paintNeedle(canvas, centerX, size.height);
    _paintHead(canvas, head);
  }

  /// A flat ellipse under the point, so the pin reads as standing, not
  /// floating.
  void _paintGroundShadow(Canvas canvas, Offset point) {
    canvas.drawOval(
      Rect.fromCenter(center: point, width: 13, height: 4),
      Paint()..color = shadow.withValues(alpha: 0.22),
    );
  }

  /// Starts inside the head (painted over it) and ends in a point.
  void _paintNeedle(Canvas canvas, double centerX, double height) {
    final path = Path()
      ..moveTo(centerX - _needleHalfWidth, 34)
      ..lineTo(centerX + _needleHalfWidth, 34)
      ..lineTo(centerX, height - 0.5)
      ..close();
    canvas.drawPath(path, Paint()..color = needle);
  }

  void _paintHead(Canvas canvas, Rect head) {
    canvas
      ..drawShadow(Path()..addOval(head), shadow, 2, false)
      ..drawOval(
        head,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.45),
            radius: 1,
            colors: [lit, fill],
          ).createShader(head),
      )
      ..drawOval(
        head.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = outline,
      );
  }

  @override
  bool shouldRepaint(_PushpinPainter oldDelegate) =>
      oldDelegate.lit != lit ||
      oldDelegate.fill != fill ||
      oldDelegate.outline != outline ||
      oldDelegate.needle != needle ||
      oldDelegate.shadow != shadow;
}
