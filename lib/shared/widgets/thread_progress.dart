import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// The thread motif, horizontal: a 2 dp track, a 3 dp coloured progress, 6 dp
/// knots for past marks and a 14 dp brass knot for "now" at the end.
///
/// [percent] and [knots] are 0 to 100 along the thread. First show draws in
/// over 420 ms (easeInOutCubic) with knots staggered 60 ms (at most 6 steps)
/// and the brass knot on springDefault. Later changes of [percent] spring.
/// Subtle fades the finished thread in, Off shows it. No ticker at rest.
class ThreadProgress extends StatefulWidget {
  const ThreadProgress({
    required this.percent,
    this.knots = const <double>[],
    this.color,
    this.haloColor,
    this.endKnot = true,
    this.animate = true,
    this.semanticLabel,
    super.key,
  });

  final double percent;
  final List<double> knots;

  /// Progress and knot colour. Defaults to `primary`.
  final Color? color;

  /// Ring round the brass knot: the colour behind the thread (the card).
  /// Defaults to `surfaceContainer`.
  final Color? haloColor;
  final bool endKnot;
  final bool animate;

  /// Spoken summary. Defaults to "Progress 72 percent, 3 marks".
  final String? semanticLabel;

  static const double height = 16;

  @override
  State<ThreadProgress> createState() => _ThreadProgressState();
}

class _ThreadProgressState extends State<ThreadProgress> with TickerProviderStateMixin {
  static const int _drawMs = 420;
  static const int _endAt = 300;
  late final AnimationController _draw;
  late final AnimationController _pct = AnimationController.unbounded(vsync: this, value: widget.percent);
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final int total = _endAt + LachesisMotion.defaultCurve.settle.inMilliseconds;
    _draw = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(_drawMs, total)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final MotionLevel level = LachesisMotion.levelOf(context);
    if (!widget.animate || level == MotionLevel.off) {
      _draw.value = 1;
    } else if (level == MotionLevel.subtle) {
      _draw.duration = LachesisMotion.fxDefault;
      _draw.forward();
    } else {
      _draw.forward();
    }
  }

  @override
  void didUpdateWidget(ThreadProgress old) {
    super.didUpdateWidget(old);
    if (old.percent == widget.percent) return;
    final MotionLevel level = LachesisMotion.levelOf(context);
    if (level == MotionLevel.off || !_draw.isCompleted) {
      _pct.value = widget.percent;
    } else {
      _pct.springTo(widget.percent, LachesisMotion.spatial(level, LachesisMotion.springDefault));
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _pct.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final bool subtle = LachesisMotion.levelOf(context) == MotionLevel.subtle;
    final int marks = widget.knots.length;
    final String label =
        widget.semanticLabel ?? 'Progress ${widget.percent.round()} percent${marks > 0 ? ', $marks ${marks == 1 ? 'mark' : 'marks'}' : ''}';
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            height: ThreadProgress.height,
            width: double.infinity,
            child: CustomPaint(
              painter: ThreadPainter(
                draw: _draw,
                percent: _pct,
                knots: widget.knots,
                color: widget.color ?? c.primary,
                track: c.surfaceContainerHighest,
                brass: c.tertiary,
                halo: widget.haloColor ?? c.surfaceContainer,
                endKnot: widget.endKnot,
                fadeIn: subtle,
                drawMs: _draw.duration!.inMilliseconds,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints a thread. Public so share cards and widgets can reuse it.
class ThreadPainter extends CustomPainter {
  ThreadPainter({
    required this.draw,
    required this.percent,
    required this.knots,
    required this.color,
    required this.track,
    required this.brass,
    required this.halo,
    required this.endKnot,
    required this.fadeIn,
    required this.drawMs,
  }) : super(repaint: Listenable.merge(<Listenable>[draw, percent]));

  final Animation<double> draw;
  final Animation<double> percent;
  final List<double> knots;
  final Color color, track, brass, halo;
  final bool endKnot;
  final bool fadeIn;
  final int drawMs;

  static const double _edge = 7;

  double _x(double pct, double w) => _edge + (pct.clamp(0, 100) / 100) * (w - 2 * _edge);

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, cy = size.height / 2;
    final double ms = draw.value * drawMs;
    final double t = fadeIn ? 1 : Curves.easeInOutCubic.transform((ms / 420).clamp(0.0, 1.0));
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(1, cy),
      Offset(w - 1, cy),
      line
        ..color = track
        ..strokeWidth = 2,
    );
    final double end = _x(percent.value, w);
    final double reach = 1 + (end - 1) * t;
    final double alpha = fadeIn ? draw.value : 1;
    if (reach > 1) {
      canvas.drawLine(
        Offset(1.5, cy),
        Offset(reach, cy),
        line
          ..color = color.withValues(alpha: alpha)
          ..strokeWidth = 3,
      );
    }
    final Paint dot = Paint()..color = color.withValues(alpha: alpha);
    for (int i = 0; i < knots.length; i++) {
      final double x = _x(knots[i], w);
      final double k = fadeIn ? 1 : ((ms - 60.0 * math.min(i, 5)) / 150).clamp(0.0, 1.0);
      if (k > 0 && (fadeIn || x <= reach + 0.5)) canvas.drawCircle(Offset(x, cy), 3 * Curves.easeOutCubic.transform(k), dot);
    }
    if (endKnot) {
      final double e = fadeIn
          ? 1
          : LachesisMotion.defaultCurve.transform(((ms - 300) / LachesisMotion.defaultCurve.settle.inMilliseconds).clamp(0.0, 1.0));
      if (e > 0) {
        canvas.drawCircle(Offset(end, cy), (7 + 3) * e, Paint()..color = halo.withValues(alpha: alpha));
        canvas.drawCircle(Offset(end, cy), 7 * e, Paint()..color = brass.withValues(alpha: alpha));
      }
    }
  }

  @override
  bool shouldRepaint(ThreadPainter o) =>
      o.color != color ||
      o.track != track ||
      o.brass != brass ||
      o.halo != halo ||
      o.knots != knots ||
      o.endKnot != endKnot ||
      o.fadeIn != fadeIn;
}
