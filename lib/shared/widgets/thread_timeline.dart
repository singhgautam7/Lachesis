import 'package:flutter/material.dart';

/// One row of the vertical thread: a gutter with the line and a knot, and
/// [child] beside it. One widget per row, so a timeline is a plain
/// `ListView.builder` of these with `first` and `last` set from the index.
///
/// The line is 2 dp `surfaceContainerHighest`. A knot is 6 dp in [color]
/// (default `primary`); [current] makes it the 14 dp brass knot ("now").
class ThreadTimelineItem extends StatelessWidget {
  const ThreadTimelineItem({
    required this.child,
    this.first = false,
    this.last = false,
    this.current = false,
    this.color,
    this.knotY = 22,
    this.haloColor,
    super.key,
  });

  final Widget child;
  final bool first;
  final bool last;
  final bool current;
  final Color? color;

  /// Distance of the knot centre from the top of the row.
  final double knotY;
  final Color? haloColor;

  /// Width of the gutter.
  static const double gutter = 32;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _GutterPainter(
        first: first,
        last: last,
        current: current,
        knotY: knotY,
        color: color ?? c.primary,
        track: c.surfaceContainerHighest,
        brass: c.tertiary,
        halo: haloColor ?? c.surface,
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: gutter),
        child: child,
      ),
    );
  }
}

class _GutterPainter extends CustomPainter {
  const _GutterPainter({
    required this.first,
    required this.last,
    required this.current,
    required this.knotY,
    required this.color,
    required this.track,
    required this.brass,
    required this.halo,
  });

  final bool first, last, current;
  final double knotY;
  final Color color, track, brass, halo;

  @override
  void paint(Canvas canvas, Size size) {
    const double x = ThreadTimelineItem.gutter / 2;
    final Paint line = Paint()
      ..color = track
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.butt;
    final double y = knotY.clamp(0.0, size.height);
    if (!first) canvas.drawLine(const Offset(x, 0), Offset(x, y), line);
    if (!last) canvas.drawLine(Offset(x, y), Offset(x, size.height), line);
    if (current) {
      canvas.drawCircle(Offset(x, y), 10, Paint()..color = halo);
      canvas.drawCircle(Offset(x, y), 7, Paint()..color = brass);
    } else {
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_GutterPainter o) =>
      o.first != first ||
      o.last != last ||
      o.current != current ||
      o.knotY != knotY ||
      o.color != color ||
      o.track != track ||
      o.brass != brass ||
      o.halo != halo;
}
