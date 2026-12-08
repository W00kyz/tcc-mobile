import 'package:flutter/material.dart';
import 'package:route_monitor/ui/motion.dart';

/// The tabs' branches stacked, the active one fading in with a short rise as
/// the one leaving fades out. Like the stock indexed stack, every branch
/// stays mounted (the map keeps its camera and the lists their scroll), and
/// the ones out of sight are offstage with their tickers off.
///
///     StatefulShellRoute(
///       navigatorContainerBuilder: (context, shell, kids) =>
///           FadingBranches(currentIndex: shell.currentIndex, children: kids),
///       ...
///     )
class FadingBranches extends StatelessWidget {
  const FadingBranches({
    required this.currentIndex,
    required this.children,
    super.key,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < children.length; i++)
        _FadingBranch(active: i == currentIndex, child: children[i]),
    ],
  );
}

class _FadingBranch extends StatefulWidget {
  const _FadingBranch({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_FadingBranch> createState() => _FadingBranchState();
}

class _FadingBranchState extends State<_FadingBranch> {
  /// Painted at all: false once a fade-out has finished, so a hidden tab
  /// costs no paint and no semantics.
  late bool _shown = widget.active;

  @override
  void didUpdateWidget(_FadingBranch old) {
    super.didUpdateWidget(old);
    if (widget.active) {
      _shown = true;
    } else if (old.active && reducedMotion(context)) {
      _shown = false;
    }
  }

  void _fadeEnded() {
    if (widget.active || !_shown) return;
    setState(() => _shown = false);
  }

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, kMotionMedium);
    return Offstage(
      offstage: !_shown,
      // Tickers run while the branch is still painted, or its own fade-out
      // (below) would freeze half way and never finish.
      child: TickerMode(
        enabled: _shown,
        child: IgnorePointer(
          ignoring: !widget.active,
          child: AnimatedSlide(
            offset: widget.active ? Offset.zero : const Offset(0, 0.02),
            duration: duration,
            curve: kMotionCurve,
            child: AnimatedOpacity(
              opacity: widget.active ? 1 : 0,
              duration: duration,
              curve: kMotionCurve,
              onEnd: _fadeEnded,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
