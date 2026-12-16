import 'package:flutter/material.dart';

/// The five nav glyphs, drawn on a 20 x 16 box like the design (Material has
/// no `stacks`). Calendar uses the Material glyph.
enum NavGlyphKind { home, trackers, calendar, insights, more }

class NavGlyph extends StatelessWidget {
  const NavGlyph(this.kind, {required this.color, required this.background, this.selected = false, super.key});

  final NavGlyphKind kind;

  /// Stroke and fill colour.
  final Color color;

  /// What the glyph sits on (the selected pill, or the nav surface): cut-outs
  /// are painted in it.
  final Color background;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    if (kind == NavGlyphKind.calendar) {
      return Icon(selected ? Icons.calendar_month_rounded : Icons.calendar_month_outlined, size: 22, color: color);
    }
    return SizedBox(width: 20, height: 16, child: CustomPaint(painter: _GlyphPainter(kind, color, background, selected)));
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.kind, this.color, this.bg, this.selected);

  final NavGlyphKind kind;
  final Color color, bg;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fill = Paint()..color = color;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    switch (kind) {
      case NavGlyphKind.home:
        final Path p = Path()
          ..moveTo(3, 7.4)
          ..lineTo(10, 1.8)
          ..lineTo(17, 7.4)
          ..lineTo(17, 13.2)
          ..arcToPoint(const Offset(15.4, 14.8), radius: const Radius.circular(1.6))
          ..lineTo(4.6, 14.8)
          ..arcToPoint(const Offset(3, 13.2), radius: const Radius.circular(1.6))
          ..close();
        if (selected) canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        if (selected) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(8.4, 9.4, 3.2, 5.4), const Radius.circular(1.2)),
            Paint()..color = bg,
          );
        }
      case NavGlyphKind.trackers:
        // Stacks: a rhombus over two chevrons.
        final Path top = Path()
          ..moveTo(10, 1.5)
          ..lineTo(18, 5.5)
          ..lineTo(10, 9.5)
          ..lineTo(2, 5.5)
          ..close();
        if (selected) canvas.drawPath(top, fill);
        canvas.drawPath(top, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 9.2)
            ..lineTo(10, 13)
            ..lineTo(17.5, 9.2),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 12.2)
            ..lineTo(10, 16)
            ..lineTo(17.5, 12.2),
          stroke..strokeWidth = 1.5,
        );
      case NavGlyphKind.insights:
        for (final (double x, double y, double h) in <(double, double, double)>[(2.5, 7, 9), (8.5, 1, 15), (14.5, 10, 6)]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 3, h), const Radius.circular(1.5)), fill);
        }
      case NavGlyphKind.more:
        final Paint bar = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = color;
        canvas.drawLine(const Offset(1, 4), const Offset(19, 4), bar);
        canvas.drawLine(const Offset(1, 12), const Offset(19, 12), bar);
        for (final Rect r in const <Rect>[Rect.fromLTWH(3.9, 0.9, 6.2, 6.2), Rect.fromLTWH(9.9, 8.9, 6.2, 6.2)]) {
          final RRect rr = RRect.fromRectAndRadius(r, const Radius.circular(2.4));
          canvas.drawRRect(rr, Paint()..color = bg);
          canvas.drawRRect(rr, stroke..strokeWidth = 1.75);
        }
      case NavGlyphKind.calendar:
        break;
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.kind != kind || o.color != color || o.bg != bg || o.selected != selected;
}
