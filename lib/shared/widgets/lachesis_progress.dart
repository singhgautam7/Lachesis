import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// The progress bar (Kuber's `KuberLinearProgress`): a 4 dp wavy line for what is done, a 4 dp gap,
/// a flat track and a stop dot at its end. It grows in on first show and eases on every change.
/// For the thread motif (marks with a knot for now) use `ThreadProgress`.
class LachesisProgress extends StatelessWidget {
  const LachesisProgress({required this.percent, this.color, this.animate = true, this.semanticLabel, super.key});

  /// 0 to 100.
  final double percent;

  /// Defaults to `primary`. Pass `error` for over a limit or past a date.
  final Color? color;
  final bool animate;

  /// Defaults to "Progress 72 percent".
  final String? semanticLabel;

  static const double height = 12;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final MotionLevel level = LachesisMotion.levelOf(context);
    final bool off = !animate || level == MotionLevel.off;
    final double v = percent.isNaN ? 0 : (percent / 100).clamp(0.0, 1.0);
    final SpringCurve curve = LachesisMotion.spatialCurve(level, LachesisMotion.standardCurve);
    final Color line = color ?? c.primary;
    return Semantics(
      label: semanticLabel ?? 'Progress ${(v * 100).round()} percent',
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: level == MotionLevel.expressive && animate ? 0 : v, end: v),
              duration: off ? Duration.zero : curve.clamped.settle,
              curve: curve.clamped,
              builder: (_, double v, _) => CustomPaint(
                painter: _WavePainter(v, line, color == null ? c.secondaryContainer : line.withValues(alpha: 0.24)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter(this.value, this.line, this.track);

  final double value;
  final Color line, track;

  static const double _stroke = 4, _half = _stroke / 2, _gap = 4, _amp = 3, _length = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, cy = size.height / 2;
    final bool full = value >= 1;
    final double end = full ? w : value * w - _gap / 2;
    final bool some = value > 0 && end > _half;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (!full) {
      final double from = some ? end + _gap + _stroke : _half;
      if (from < w - _half) canvas.drawLine(Offset(from, cy), Offset(w - _half, cy), p..color = track);
      canvas.drawCircle(Offset(w - _half, cy), _half, Paint()..color = line);
    }
    if (!some) return;
    final Path path = Path()..moveTo(_half, cy);
    for (double x = _half; x <= end - _half; x += 1) {
      path.lineTo(x, cy - _amp * math.sin((x - _half) / _length * 2 * math.pi));
    }
    canvas.drawPath(path, p..color = line);
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.value != value || o.line != line || o.track != track;
}
