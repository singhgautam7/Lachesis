import 'package:flutter/material.dart';

/// A small line of [points], 2 dp, round joins, scaled to its box. The last
/// point gets a dot in [dotColor] (brass: "the latest point") when given. Pass
/// [fill] for the area under the line. Needs two points or it draws nothing.
class Sparkline extends StatelessWidget {
  const Sparkline({
    required this.points,
    this.width = 130,
    this.height = 24,
    this.color,
    this.fill,
    this.dotColor,
    this.semanticLabel,
    super.key,
  });

  final List<double> points;
  final double width;
  final double height;
  final Color? color;
  final Color? fill;
  final Color? dotColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final Color line = color ?? Theme.of(context).colorScheme.primary;
    return Semantics(
      label: semanticLabel ?? 'Trend, ${points.length} points',
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(size: Size(width, height), painter: _SparkPainter(points, line, fill, dotColor)),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.pts, this.color, this.fill, this.dot);

  final List<double> pts;
  final Color color;
  final Color? fill, dot;

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    double mn = pts.first, mx = pts.first;
    for (final double p in pts) {
      if (p < mn) mn = p;
      if (p > mx) mx = p;
    }
    final double span = mx - mn == 0 ? 1 : mx - mn;
    final Path path = Path();
    Offset last = Offset.zero;
    for (int i = 0; i < pts.length; i++) {
      final Offset o = Offset(i * size.width / (pts.length - 1), size.height - 2 - (pts[i] - mn) / span * (size.height - 4));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      last = o;
    }
    if (fill != null) {
      final Path area = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(area, Paint()..color = fill!);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    if (dot != null) canvas.drawCircle(last, 3.5, Paint()..color = dot!);
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.pts != pts || o.color != color || o.fill != fill || o.dot != dot;
}
